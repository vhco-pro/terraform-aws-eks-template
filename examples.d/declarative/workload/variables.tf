variable "region" { type = string }
variable "cluster_name" { type = string }
variable "kubernetes_version" { type = string }
variable "enabled_cluster_log_types" {
  description = "Override the EKS module's control-plane logging defaults."
  type        = set(string)
  default     = null
}

variable "kms_key_arn" {
  description = "Optional ARN of an existing customer-managed KMS key for the workload cluster."
  type        = string
  default     = null
}

variable "subnet_ids" { type = set(string) }
variable "cluster_role_arn" { type = string }
variable "management_role_arn" { type = string }
variable "target_role_name" { type = string }
variable "access_policy_arn" { type = string }
variable "target_namespaces" {
  type    = set(string)
  default = []
}

variable "auto_mode" {
  type = object({
    node_role_arn = string
    node_pools    = optional(set(string), ["general-purpose", "system"])
  })
  default = null
}

variable "node_groups" {
  type = map(object({
    node_role_arn  = string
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
    max_unavailable = optional(number)
  }))
  default = {}
}

variable "manage_pod_identity_agent" {
  type    = bool
  default = false
}

variable "platform_addons" {
  description = "Optional EKS add-ons by name. See the root module for configuration and role requirements."
  type = map(object({
    version            = string
    configuration_json = optional(string)
    role_arn           = optional(string)
    adopt_existing     = optional(bool, false)
  }))
  default = {}
}

variable "controller_identities" {
  description = "Pod Identity bindings for independently deployed controllers."
  type = map(object({
    namespace       = string
    service_account = string
    role_arn        = string
  }))
  default = {}
}

variable "access_entries" {
  description = "Optional additional cluster or namespace access grants."
  type = map(object({
    principal_arn = string
    policy_arn    = string
    namespaces    = optional(set(string), [])
  }))
  default = {}
}

variable "private_dns" {
  description = "Optional Route 53 Resolver endpoint for private API resolution."
  type = object({
    direction          = string
    vpc_id             = string
    subnet_ids         = set(string)
    security_group_ids = set(string)
    forwarding_rules   = optional(map(set(string)), {})
  })
  default = null
}
