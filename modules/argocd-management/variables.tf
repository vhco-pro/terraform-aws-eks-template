variable "cluster_name" {
  description = "Existing management EKS cluster."
  type        = string
}

variable "role_name" {
  description = "Name of the role EKS Pod Identity grants to Argo CD."
  type        = string
}

variable "namespace" {
  description = "Namespace in which Argo CD runs."
  type        = string
  default     = "argocd"
}

variable "service_accounts" {
  description = "Argo CD service accounts that connect to remote clusters."
  type        = set(string)
  default     = ["argocd-application-controller", "argocd-server"]
}

variable "target_role_arns" {
  description = "Exact workload roles Argo CD may assume. These can be calculated from planned role names."
  type        = set(string)

  validation {
    condition     = length(var.target_role_arns) > 0 && alltrue([for arn in var.target_role_arns : !strcontains(arn, "*")])
    error_message = "Supply at least one exact target IAM role ARN."
  }
}

variable "eso" {
  description = "Optional separate Pod Identity association for External Secrets Operator."
  type = object({
    role_name    = string
    namespace    = string
    account_name = string
    secret_arns  = set(string)
    kms_key_arns = optional(set(string), [])
  })
  default = null

  validation {
    condition     = var.eso == null ? true : length(var.eso.secret_arns) > 0
    error_message = "An ESO association needs Secrets Manager read scope."
  }
}
