variable "cluster" {
  description = "Endpoint and encoded CA for an existing or just-provisioned EKS cluster."
  type = object({
    name                  = string
    server                = string
    certificate_authority = string
  })
}

variable "management_role_arn" {
  description = "Exact Pod Identity role for Argo CD in the management cluster."
  type        = string
}

variable "role_name" {
  description = "Name of the target role assumed by Argo CD."
  type        = string
}

variable "access_policy_arn" {
  description = "EKS access policy sized to the resources Argo CD manages."
  type        = string
}

variable "namespaces" {
  description = "Scopes both EKS authorization and Argo CD registration. Empty selects cluster scope."
  type        = set(string)
  default     = []
}

variable "metadata_secret" {
  description = "Secrets Manager entry for declarative onboarding. Null selects the direct workflow without metadata storage."
  type = object({
    name       = string
    kms_key_id = optional(string)
  })
  default = null
}
