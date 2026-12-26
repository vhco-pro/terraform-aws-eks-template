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

variable "cluster_role_arn" {
  description = "Caller-managed EKS service role with the policies required for the selected compute mode."
  type        = string
}

variable "auto_mode" {
  description = "Optional EKS Auto Mode settings. Leave null for conventional EKS."
  type = object({
    node_role_arn = string
    node_pools    = optional(set(string), ["general-purpose", "system"])
  })
  default = null
}

variable "node_groups" {
  description = "Managed node groups keyed by stable name. They may also be used alongside Auto Mode."
  type = map(object({
    node_role_arn  = string
    subnet_ids     = set(string)
    instance_types = set(string)
    min_size       = number
    desired_size   = number
    max_size       = number
    capacity_type  = optional(string, "ON_DEMAND")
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
}

variable "manage_pod_identity_agent" {
  description = "Install the agent as an EKS add-on for conventional EKS. Enable this for managed nodes in mixed clusters if the agent is not already managed by the caller."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags supplied by the caller."
  type        = map(string)
  default     = {}
}
