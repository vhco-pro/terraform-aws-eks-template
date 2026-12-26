# Argo CD cluster registration

Create the Argo CD cluster Secret on the management cluster. Pass the connection metadata produced by the workload configuration.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_kubernetes"></a> [kubernetes](#requirement\_kubernetes) | >= 2.37, < 4.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_kubernetes"></a> [kubernetes](#provider\_kubernetes) | >= 2.37, < 4.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [kubernetes_secret_v1.cluster](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/secret_v1) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_labels"></a> [labels](#input\_labels) | Optional cluster selection labels for Argo CD ApplicationSets. | `map(string)` | `{}` | no |
| <a name="input_namespace"></a> [namespace](#input\_namespace) | Argo CD namespace on the management cluster. | `string` | `"argocd"` | no |
| <a name="input_target"></a> [target](#input\_target) | Workload cluster connection and role from the target module. | <pre>object({<br/>    name                  = string<br/>    server                = string<br/>    certificate_authority = string<br/>    role_arn              = string<br/>    namespaces            = optional(set(string), [])<br/>  })</pre> | n/a | yes |

## Outputs

No outputs.
<!-- END_TF_DOCS -->
