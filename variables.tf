variable "name" {
  description = "EKS cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS Kubernetes minor version available in the target region. Requires 1.28 or later for AWS-owned envelope encryption."
  type        = string

  validation {
    condition = try(
      can(regex("^1\\.[1-9][0-9]*$", var.kubernetes_version)) &&
      tonumber(split(".", var.kubernetes_version)[1]) >= 28,
      false
    )
    error_message = "Use an EKS Kubernetes minor version of 1.28 or later in major.minor format."
  }
}

variable "enabled_cluster_log_types" {
  description = "Control-plane log types to send to CloudWatch Logs. Null enables all five types."
  type        = set(string)
  default     = null

  validation {
    condition = var.enabled_cluster_log_types == null ? true : length(setsubtract(
      var.enabled_cluster_log_types,
      toset(["api", "audit", "authenticator", "controllerManager", "scheduler"])
    )) == 0
    error_message = "Choose control-plane log types from api, audit, authenticator, controllerManager, and scheduler."
  }
}

variable "kms_key_arn" {
  description = "ARN of an existing customer-managed KMS key for EKS envelope encryption. Null uses the AWS-owned key."
  type        = string
  default     = null

  validation {
    condition = var.kms_key_arn == null || can(regex(
      "^arn:aws(-[a-z0-9-]+)?:kms:[a-z0-9-]+:[0-9]{12}:key/[a-zA-Z0-9-]+$",
      var.kms_key_arn
    ))
    error_message = "Supply a KMS key ARN (arn:...:kms:...:key/...) or null."
  }
}

variable "subnet_ids" {
  description = "Cluster subnets. Supply subnets in at least two Availability Zones."
  type        = set(string)
}

variable "security_group_ids" {
  description = "Extra security groups for the cluster's network interfaces."
  type        = set(string)
  default     = []
}

variable "public_endpoint_cidrs" {
  description = "Allowed CIDRs for the public API endpoint. An empty set leaves it private."
  type        = set(string)
  default     = []
}

variable "create_iam_roles" {
  description = "Create missing cluster and node roles. Existing role ARNs take precedence."
  type        = bool
  default     = false
}

variable "cluster_role_arn" {
  description = "Existing EKS service role. Omit only when create_iam_roles is enabled."
  type        = string
  default     = null
}

variable "auto_mode" {
  description = "Optional EKS Auto Mode settings. Leave null for conventional EKS."
  type = object({
    node_role_arn = optional(string)
    node_pools    = optional(set(string), ["general-purpose", "system"])
  })
  default = null
}

variable "node_groups" {
  description = "Managed node groups keyed by stable name. They may also be used alongside Auto Mode."
  type = map(object({
    node_role_arn  = optional(string)
    subnet_ids     = set(string)
    instance_types = set(string)
    min_size       = number
    desired_size   = number
    max_size       = number
    capacity_type  = optional(string, "ON_DEMAND")
    launch_template = optional(object({
      id      = string
      version = number
    }))
    managed_launch_template = optional(object({
      ami_id           = optional(string)
      bootstrap_script = optional(string)
      volume_size_gib  = optional(number, 40)
      root_device_name = optional(string, "/dev/xvda")
      kms_key_arn      = optional(string)
    }))
    max_unavailable = optional(number)
    create_timeout  = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for group in values(var.node_groups) :
      group.min_size >= 0 && group.min_size <= group.desired_size && group.desired_size <= group.max_size &&
      contains(["ON_DEMAND", "SPOT"], group.capacity_type)
    ])
    error_message = "Use ON_DEMAND or SPOT and set 0 <= min_size <= desired_size <= max_size."
  }

  validation {
    condition = alltrue([
      for group in values(var.node_groups) :
      (group.launch_template == null || group.managed_launch_template == null) &&
      (group.launch_template == null ? true : (
        can(regex("^lt-[0-9a-f]+$", group.launch_template.id)) &&
        group.launch_template.version >= 1 && floor(group.launch_template.version) == group.launch_template.version
      )) &&
      (group.max_unavailable == null ? true : (
        group.max_unavailable >= 1 && group.max_unavailable <= 100 && floor(group.max_unavailable) == group.max_unavailable
      ))
    ])
    error_message = "Choose either an existing launch template with a positive integer version or a module-managed template. Set max_unavailable to an integer from 1 to 100."
  }

  validation {
    condition = alltrue([
      for group in values(var.node_groups) : group.create_timeout == null || can(regex("^[1-9][0-9]*(h([0-9]+m)?|m|s)$", group.create_timeout))
    ])
    error_message = "Set create_timeout to a positive duration such as 90m, 2h or 1h30m."
  }

  validation {
    condition = alltrue([
      for group in values(var.node_groups) : group.managed_launch_template == null ? true : (
        (group.managed_launch_template.ami_id == null || can(regex("^ami-[0-9a-f]{8}([0-9a-f]{9})?$", group.managed_launch_template.ami_id))) &&
        group.managed_launch_template.volume_size_gib >= 1 && floor(group.managed_launch_template.volume_size_gib) == group.managed_launch_template.volume_size_gib &&
        startswith(group.managed_launch_template.root_device_name, "/dev/") &&
        (group.managed_launch_template.bootstrap_script == null ? true : (
          startswith(group.managed_launch_template.bootstrap_script, "#!") &&
          !strcontains(group.managed_launch_template.bootstrap_script, "--eks-node-bootstrap")
        ))
      )
    ])
    error_message = "Use an EC2 AMI ID, a positive integer volume size, a /dev/ root device and a script with a shebang."
  }
}

variable "manage_pod_identity_agent" {
  description = "Install the agent as an EKS add-on for conventional EKS. Enable this for managed nodes in mixed clusters if the agent is not already managed by the caller."
  type        = bool
  default     = false
}

variable "platform_addons" {
  description = "Optional EKS-managed add-ons keyed by name. Pin a compatible version and provide a role for storage drivers. Set adopt_existing only when replacing a self-managed installation."
  type = map(object({
    version            = string
    configuration_json = optional(string)
    role_arn           = optional(string)
    adopt_existing     = optional(bool, false)
  }))
  default = {}

  validation {
    condition = alltrue([
      for name, addon in var.platform_addons :
      contains(["vpc-cni", "kube-proxy", "coredns", "aws-ebs-csi-driver", "aws-efs-csi-driver", "aws-mountpoint-s3-csi-driver"], name) &&
      length(trimspace(addon.version)) > 0 &&
      (addon.configuration_json == null || can(keys(jsondecode(addon.configuration_json)))) &&
      (addon.role_arn == null || can(regex("^arn:aws(-[a-z0-9-]+)?:iam::[0-9]{12}:role/[^*?]+$", addon.role_arn)))
    ])
    error_message = "Use EKS networking or storage add-ons only. Deploy software through Argo CD. Provide a pinned version, optional JSON object and exact role ARN where required."
  }
}

variable "controller_identities" {
  description = "Optional Pod Identity associations for separately installed controllers, keyed by stable name. Supply an existing scoped role or an existing policy for a new role."
  type = map(object({
    namespace       = string
    service_account = string
    role_arn        = optional(string)
    policy_arn      = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for identity in values(var.controller_identities) :
      length(trimspace(identity.namespace)) > 0 && length(trimspace(identity.service_account)) > 0 &&
      (identity.role_arn == null ? can(regex("^arn:aws(-[a-z0-9-]+)?:iam::([0-9]{12}|aws):policy/[^*?]+$", identity.policy_arn)) : (
        identity.policy_arn == null && can(regex("^arn:aws(-[a-z0-9-]+)?:iam::[0-9]{12}:role/[^*?]+$", identity.role_arn))
      ))
      ]) && length(distinct([
        for identity in values(var.controller_identities) : "${identity.namespace}/${identity.service_account}"
    ])) == length(var.controller_identities)
    error_message = "Use a unique namespace and service account pair with either an existing role ARN or one policy ARN for a new role."
  }
}

variable "access_entries" {
  description = "Optional EKS access entries keyed by stable name. Supply a principal and an EKS access policy. Empty namespaces grant cluster-wide access."
  type = map(object({
    principal_arn = string
    policy_arn    = string
    namespaces    = optional(set(string), [])
  }))
  default = {}

  validation {
    condition = alltrue([
      for entry in values(var.access_entries) :
      can(regex("^arn:aws(-[a-z0-9-]+)?:iam::[0-9]{12}:(role|user)/[^*?]+$", entry.principal_arn)) &&
      can(regex("^arn:aws(-[a-z0-9-]+)?:eks::aws:cluster-access-policy/[a-zA-Z0-9-]+$", entry.policy_arn))
    ]) && length(distinct([for entry in values(var.access_entries) : entry.principal_arn])) == length(var.access_entries)
    error_message = "Use one entry per IAM principal with an exact principal ARN and EKS access policy ARN."
  }
}

variable "private_dns" {
  description = "Optional Route 53 Resolver endpoint for private API resolution. Provide subnets in distinct AZs and scoped DNS security groups. Outbound rules map exact workload API hostnames to inbound resolver addresses."
  type = object({
    direction          = string
    vpc_id             = string
    subnet_ids         = set(string)
    security_group_ids = set(string)
    forwarding_rules   = optional(map(set(string)), {})
  })
  default = null

  validation {
    condition = var.private_dns == null ? true : (
      contains(["INBOUND", "OUTBOUND"], var.private_dns.direction) &&
      length(var.private_dns.subnet_ids) >= 2 && length(var.private_dns.security_group_ids) > 0 &&
      (var.private_dns.direction == "OUTBOUND" || length(var.private_dns.forwarding_rules) == 0) &&
      alltrue([
        for hostname, ips in var.private_dns.forwarding_rules :
        can(regex("^[a-zA-Z0-9-]+([.][a-zA-Z0-9-]+)+$", hostname)) &&
        length(ips) >= 2 && alltrue([for ip in ips : can(cidrnetmask("${ip}/32"))])
      ])
    )
    error_message = "Use an inbound or outbound endpoint in at least two subnets. Only outbound endpoints accept hostname rules with two or more IPv4 targets."
  }
}

variable "tags" {
  description = "Tags supplied by the caller."
  type        = map(string)
  default     = {}
}
