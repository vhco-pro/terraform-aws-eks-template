variable "target" {
  description = "Workload cluster connection and role from the target module."
  type = object({
    name                  = string
    server                = string
    certificate_authority = string
    role_arn              = string
    namespaces            = optional(set(string), [])
  })
}

variable "namespace" {
  description = "Argo CD namespace on the management cluster."
  type        = string
  default     = "argocd"
}

variable "labels" {
  description = "Optional cluster selection labels for Argo CD ApplicationSets."
  type        = map(string)
  default     = {}
}
