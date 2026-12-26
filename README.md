# Terraform AWS EKS template

Provision an EKS cluster with Auto Mode, managed node groups, or both. Register it with Argo CD through Terraform or through Git and External Secrets Operator.

| Stage | Example | Outcome |
| --- | --- | --- |
| Management bootstrap | [Management](examples.d/management/) | Associates Argo CD service accounts with a management IAM role, with optional separate ESO access. |
| Automated onboarding | [Workload](examples.d/automated/workload/) and [registration](examples.d/automated/registration/) | Provisions the cluster and target authorization, then applies the registration Secret to the management cluster. |
| Declarative onboarding | [Workload](examples.d/declarative/workload/) and [GitOps](examples.d/declarative/gitops/) | Provisions the cluster and target authorization, publishes connection metadata, then reconciles the registration from Git. |

## Cluster and identity inputs

Supply an existing VPC with suitable subnets and the access entries you need for cluster administration. Set `create_iam_roles = true` to create missing cluster and node roles, or supply existing ARNs. See [IAM and node bootstrap](docs/platform-services.md#iam-and-node-bootstrap).
New clusters default to a private API endpoint and use API-based EKS access entries.
EKS Auto Mode's compute, storage and load balancing settings move together.
This template treats the compute configuration as a choice at cluster creation. Plan existing-cluster migrations separately because changing the bootstrap add-on setting can force replacement.
For a conventional management cluster, install the EKS Pod Identity Agent and ensure it is available on the nodes that run Argo CD and ESO. Auto Mode supplies it for Auto Mode compute.

Install Argo CD on the management cluster first. Choose the workload role names so the management role can be scoped to their exact ARNs before the workload roles exist.
Use separate Terraform states for management bootstrap, workload provisioning and the Kubernetes provider stage.
For the direct path, pass the workload state's `registration` output to the registration example and point its kubeconfig at the management API.
The runner's management API credentials are separate from Argo CD's runtime Pod Identity.

For the Git path, supply the optional ESO identity input in the management root. Use read-scoped Secrets Manager ARNs for the target metadata; where the vault uses a customer-managed KMS key, grant key access as well.
Manually apply the [ESO Application](examples.d/management/gitops/external-secrets.yaml) and wait for its CRDs, then set the region and example cluster name in the [Git overlay](examples.d/declarative/gitops/).
The ESO pod uses its own AWS credentials from Pod Identity.
Use one writer for a cluster Secret and scope the target access policy to what Argo CD manages.

## Platform services

Both workload examples accept optional EKS networking and storage add-ons, controller identities, access entries and private DNS settings. Apply Argo CD Applications manually on the management cluster. See [platform services](docs/platform-services.md) for compute modes, version selection and [Argo CD deployment](docs/platform-services.md#bootstrap-applications-through-argo-cd).

## Control-plane logging and encryption

Both workload examples enable all five EKS control-plane log types by default.
Set `enabled_cluster_log_types` to the types you want to send to CloudWatch Logs. Use an empty set to disable export.
CloudWatch log ingestion and storage are billed at the standard rates. [AWS control-plane logging](https://docs.aws.amazon.com/eks/latest/userguide/control-plane-logs.html)

EKS uses an AWS-owned key for envelope encryption on Kubernetes 1.28 and later.
For a customer-managed key, set `kms_key_arn` to an existing symmetric KMS key ARN in the cluster's Region.
Changing or removing an associated customer-managed key can require cluster replacement. Review the plan before applying either change. [AWS envelope encryption](https://docs.aws.amazon.com/eks/latest/userguide/envelope-encryption.html) · [AWS key association](https://docs.aws.amazon.com/eks/latest/eksctl/kms-encryption.html)

## Verify

Use the tool versions in [`.tool-versions`](.tool-versions). Run `scripts/verify.sh` from the checkout.
It validates all four Terraform examples using their committed provider locks. Terraform and OpenTofu validate the reusable modules and run the mocked tests. The script also checks formatting, generated docs, secrets, workflows and Terraform policy. [The GitOps check](scripts/verify-gitops.sh) renders the pinned charts from the Argo CD applications and verifies the service accounts, ESO CRDs and controller arguments.
Run `terraform-docs .` to update the generated reference below and the references in [`modules/`](modules/).

Run [`scripts/verify-emulator.sh`](scripts/verify-emulator.sh) with Docker for the EKS API lifecycle. Floci runs in mock mode with synthetic credentials and a disposable VPC and subnets. The AWS provider creates IAM roles and policy attachments, a cluster, a launch template, a managed node group and CoreDNS. It checks for drift, updates tags and destroys the fixture. The test does not run Kubernetes workloads or validate live IAM permissions.

In a disposable environment, first check whether the target appears in Argo CD, then sync a small Application in an allowed namespace to exercise authentication and authorization.

## Releases

The shared GitHub release workflow calculates a version with its bundled GitVersion configuration after verification. It produces an exact `v`-prefixed tag and release notes.
Use the workflow's dry-run option to check the version and notes before publishing.

## License

[Apache-2.0](LICENSE) · [Source and releases](https://github.com/vhco-pro/terraform-aws-eks-template)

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
| [aws_eks_access_entry.principal](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_entry) | resource |
| [aws_eks_access_policy_association.principal](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_policy_association) | resource |
| [aws_eks_addon.platform](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_eks_addon.pod_identity](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_eks_cluster.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster) | resource |
| [aws_eks_node_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_node_group) | resource |
| [aws_eks_pod_identity_association.controller](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_pod_identity_association) | resource |
| [aws_iam_role.compute](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.controller](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.compute](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_role_policy_attachment.controller](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_launch_template.node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/launch_template) | resource |
| [aws_route53_resolver_endpoint.private_api](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_resolver_endpoint) | resource |
| [aws_route53_resolver_rule.private_api](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_resolver_rule) | resource |
| [aws_route53_resolver_rule_association.private_api](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_resolver_rule_association) | resource |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_access_entries"></a> [access\_entries](#input\_access\_entries) | Optional EKS access entries keyed by stable name. Supply a principal and an EKS access policy. Empty namespaces grant cluster-wide access. | <pre>map(object({<br/>    principal_arn = string<br/>    policy_arn    = string<br/>    namespaces    = optional(set(string), [])<br/>  }))</pre> | `{}` | no |
| <a name="input_auto_mode"></a> [auto\_mode](#input\_auto\_mode) | Optional EKS Auto Mode settings. Leave null for conventional EKS. | <pre>object({<br/>    node_role_arn = optional(string)<br/>    node_pools    = optional(set(string), ["general-purpose", "system"])<br/>  })</pre> | `null` | no |
| <a name="input_cluster_role_arn"></a> [cluster\_role\_arn](#input\_cluster\_role\_arn) | Existing EKS service role. Omit only when create\_iam\_roles is enabled. | `string` | `null` | no |
| <a name="input_controller_identities"></a> [controller\_identities](#input\_controller\_identities) | Optional Pod Identity associations for separately installed controllers, keyed by stable name. Supply an existing scoped role or an existing policy for a new role. | <pre>map(object({<br/>    namespace       = string<br/>    service_account = string<br/>    role_arn        = optional(string)<br/>    policy_arn      = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_create_iam_roles"></a> [create\_iam\_roles](#input\_create\_iam\_roles) | Create missing cluster and node roles. Existing role ARNs take precedence. | `bool` | `false` | no |
| <a name="input_enabled_cluster_log_types"></a> [enabled\_cluster\_log\_types](#input\_enabled\_cluster\_log\_types) | Control-plane log types to send to CloudWatch Logs. Null enables all five types. | `set(string)` | `null` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | ARN of an existing customer-managed KMS key for EKS envelope encryption. Null uses the AWS-owned key. | `string` | `null` | no |
| <a name="input_kubernetes_version"></a> [kubernetes\_version](#input\_kubernetes\_version) | EKS Kubernetes minor version available in the target region. Requires 1.28 or later for AWS-owned envelope encryption. | `string` | n/a | yes |
| <a name="input_manage_pod_identity_agent"></a> [manage\_pod\_identity\_agent](#input\_manage\_pod\_identity\_agent) | Install the agent as an EKS add-on for conventional EKS. Enable this for managed nodes in mixed clusters if the agent is not already managed by the caller. | `bool` | `false` | no |
| <a name="input_name"></a> [name](#input\_name) | EKS cluster name. | `string` | n/a | yes |
| <a name="input_node_groups"></a> [node\_groups](#input\_node\_groups) | Managed node groups keyed by stable name. They may also be used alongside Auto Mode. | <pre>map(object({<br/>    node_role_arn  = optional(string)<br/>    subnet_ids     = set(string)<br/>    instance_types = set(string)<br/>    min_size       = number<br/>    desired_size   = number<br/>    max_size       = number<br/>    capacity_type  = optional(string, "ON_DEMAND")<br/>    launch_template = optional(object({<br/>      id      = string<br/>      version = number<br/>    }))<br/>    managed_launch_template = optional(object({<br/>      ami_id           = optional(string)<br/>      bootstrap_script = optional(string)<br/>      volume_size_gib  = optional(number, 40)<br/>      root_device_name = optional(string, "/dev/xvda")<br/>      kms_key_arn      = optional(string)<br/>    }))<br/>    max_unavailable = optional(number)<br/>    create_timeout  = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_platform_addons"></a> [platform\_addons](#input\_platform\_addons) | Optional EKS-managed add-ons keyed by name. Pin a compatible version and provide a role for storage drivers. Set adopt\_existing only when replacing a self-managed installation. | <pre>map(object({<br/>    version            = string<br/>    configuration_json = optional(string)<br/>    role_arn           = optional(string)<br/>    adopt_existing     = optional(bool, false)<br/>  }))</pre> | `{}` | no |
| <a name="input_private_dns"></a> [private\_dns](#input\_private\_dns) | Optional Route 53 Resolver endpoint for private API resolution. Provide subnets in distinct AZs and scoped DNS security groups. Outbound rules map exact workload API hostnames to inbound resolver addresses. | <pre>object({<br/>    direction          = string<br/>    vpc_id             = string<br/>    subnet_ids         = set(string)<br/>    security_group_ids = set(string)<br/>    forwarding_rules   = optional(map(set(string)), {})<br/>  })</pre> | `null` | no |
| <a name="input_public_endpoint_cidrs"></a> [public\_endpoint\_cidrs](#input\_public\_endpoint\_cidrs) | Allowed CIDRs for the public API endpoint. An empty set leaves it private. | `set(string)` | `[]` | no |
| <a name="input_security_group_ids"></a> [security\_group\_ids](#input\_security\_group\_ids) | Extra security groups for the cluster's network interfaces. | `set(string)` | `[]` | no |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | Cluster subnets. Supply subnets in at least two Availability Zones. | `set(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags supplied by the caller. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_cluster"></a> [cluster](#output\_cluster) | Connection metadata to pass into a separate registration stack. |
| <a name="output_private_dns"></a> [private\_dns](#output\_private\_dns) | Resolver endpoint and addresses for the other VPC. Null when private DNS forwarding is disabled. |
| <a name="output_role_arns"></a> [role\_arns](#output\_role\_arns) | Effective roles for the cluster, Auto Mode and managed node groups. |
<!-- END_TF_DOCS -->
