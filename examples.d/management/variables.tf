variable "region" { type = string }
variable "management_cluster_name" { type = string }
variable "argocd_role_name" { type = string }
variable "target_role_arns" { type = set(string) }
variable "eso" {
  type = object({
    role_name    = string
    namespace    = string
    account_name = string
    secret_arns  = set(string)
    kms_key_arns = optional(set(string), [])
  })
  default = null
}
