variable "management_kubeconfig_path" { type = string }
variable "management_context" { type = string }
variable "target" {
  type = object({
    name                  = string
    server                = string
    certificate_authority = string
    role_arn              = string
    namespaces            = optional(set(string), [])
  })
}
