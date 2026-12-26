# Argo CD target access

Grant the management identity access to a workload EKS cluster. Optionally publish connection metadata for External Secrets Operator.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0, < 7.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.0, < 7.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_eks_access_entry.argocd](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_entry) | resource |
| [aws_eks_access_policy_association.argocd](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_policy_association) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_secretsmanager_secret.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret) | resource |
| [aws_secretsmanager_secret_version.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version) | resource |
| [aws_iam_policy_document.trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_access_policy_arn"></a> [access\_policy\_arn](#input\_access\_policy\_arn) | EKS access policy sized to the resources Argo CD manages. | `string` | n/a | yes |
| <a name="input_cluster"></a> [cluster](#input\_cluster) | Endpoint and encoded CA for an existing or just-provisioned EKS cluster. | <pre>object({<br/>    name                  = string<br/>    server                = string<br/>    certificate_authority = string<br/>  })</pre> | n/a | yes |
| <a name="input_management_role_arn"></a> [management\_role\_arn](#input\_management\_role\_arn) | Exact Pod Identity role for Argo CD in the management cluster. | `string` | n/a | yes |
| <a name="input_metadata_secret"></a> [metadata\_secret](#input\_metadata\_secret) | Secrets Manager entry for declarative onboarding. Null selects the direct workflow without metadata storage. | <pre>object({<br/>    name       = string<br/>    kms_key_id = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_namespaces"></a> [namespaces](#input\_namespaces) | Scopes both EKS authorization and Argo CD registration. Empty selects cluster scope. | `set(string)` | `[]` | no |
| <a name="input_role_name"></a> [role\_name](#input\_role\_name) | Name of the target role assumed by Argo CD. | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_registration"></a> [registration](#output\_registration) | Connection parameters for the automated registration stage. |
<!-- END_TF_DOCS -->
