# Argo CD management identity

Associate Argo CD service accounts with the IAM role they use on the management cluster. The optional ESO identity reads cluster connection metadata.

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
| [aws_eks_pod_identity_association.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_pod_identity_association) | resource |
| [aws_iam_role.pod](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.assume_target](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.eso](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_policy_document.assume_target](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.eso](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.pod_trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | Existing management EKS cluster. | `string` | n/a | yes |
| <a name="input_eso"></a> [eso](#input\_eso) | Optional separate Pod Identity association for External Secrets Operator. | <pre>object({<br/>    role_name    = string<br/>    namespace    = string<br/>    account_name = string<br/>    secret_arns  = set(string)<br/>    kms_key_arns = optional(set(string), [])<br/>  })</pre> | `null` | no |
| <a name="input_namespace"></a> [namespace](#input\_namespace) | Namespace in which Argo CD runs. | `string` | `"argocd"` | no |
| <a name="input_role_name"></a> [role\_name](#input\_role\_name) | Name of the role EKS Pod Identity grants to Argo CD. | `string` | n/a | yes |
| <a name="input_service_accounts"></a> [service\_accounts](#input\_service\_accounts) | Argo CD service accounts that connect to remote clusters. | `set(string)` | <pre>[<br/>  "argocd-application-controller",<br/>  "argocd-server"<br/>]</pre> | no |
| <a name="input_target_role_arns"></a> [target\_role\_arns](#input\_target\_role\_arns) | Exact workload roles Argo CD may assume. These can be calculated from planned role names. | `set(string)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_role_arn"></a> [role\_arn](#output\_role\_arn) | IAM role that workload clusters should trust. |
<!-- END_TF_DOCS -->
