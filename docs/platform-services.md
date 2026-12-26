# EKS platform services

Start with the [automated](../examples.d/automated/workload/) or [declarative](../examples.d/declarative/workload/) workload. Add the inputs below to that root. Each service is opt-in. Supply the VPC and subnets.

## Choose compute and add-ons

| Compute | Cluster DNS and networking | Storage and load balancing |
| --- | --- | --- |
| Auto Mode only | Set `auto_mode` and leave `node_groups` empty. EKS supplies CoreDNS, networking and Pod Identity. | Use native block storage and load balancing. |
| Managed groups | Set `node_groups`. Decide who manages CoreDNS, VPC CNI, kube-proxy and the Pod Identity Agent. | Add the EBS CSI driver for EBS volumes. Install AWS Load Balancer Controller for ALB and NLB workloads. |
| Mixed | Set both inputs. Cover the conventional nodes with the managed group dependencies, including the agent. | Choose explicit storage and load balancer classes for each workload. Check controller ownership before enabling both paths. |

[EKS add-ons](https://docs.aws.amazon.com/eks/latest/userguide/eks-add-ons.html) · [Auto Mode networking](https://docs.aws.amazon.com/eks/latest/userguide/auto-networking.html)

Managed groups can reference an existing `launch_template = { id = "lt-0123456789abcdef0", version = 4 }` and set `max_unavailable = 1` for rolling updates. Put custom AMIs, bootstrap scripts, encrypted disks and instance metadata settings in the launch template. Leave instance type selection to the node group. Review replacement before adding a launch template to an existing group.

Set `create_timeout = "90m"` inside a managed node group when provisioning takes longer. Leave it unset to use the provider's 60-minute default. This changes only the wait for node group creation. [AWS provider timeouts](https://github.com/hashicorp/terraform-provider-aws/blob/v6.75.0/website/docs/r/eks_node_group.html.markdown#timeouts)

## IAM and node bootstrap

Set `create_iam_roles = true` to create only the missing roles. The module uses one cluster role, one Auto Mode node role and one shared managed node role as needed. A supplied ARN takes precedence. The `role_arns` output identifies the effective roles. The runner needs permission to create roles, attach the policies and pass the roles to EKS.

The managed node role includes VPC CNI permissions for the default IPv4 setup. If you already give `aws-node` its own identity, pass a narrower existing node role. Auto Mode uses its own minimal node policy. [Managed node role](https://docs.aws.amazon.com/eks/latest/userguide/create-node-role.html) · [Auto Mode roles](https://docs.aws.amazon.com/eks/latest/userguide/auto-learn-iam.html)

For managed nodes, set `managed_launch_template = {}` inside a node group to use the EKS-selected image, a 40 GiB encrypted gp3 root disk and IMDSv2. Leave both template inputs unset to use EKS defaults. To use your own template, set `launch_template` instead. A group can use only one of these paths.

```hcl
create_iam_roles = true
node_groups = {
  general = {
    subnet_ids     = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
    instance_types = ["m7i.large"]
    min_size       = 1
    desired_size   = 2
    max_size       = 4
    create_timeout = "90m"
    managed_launch_template = {
      volume_size_gib  = 64
      bootstrap_script = <<-SCRIPT
        #!/bin/bash
        set -eu
        install -d -m 0755 /opt/platform
      SCRIPT
    }
  }
}
```

With the EKS image, the script is a MIME part and EKS adds its bootstrap data. For a custom AL2023 image, set `ami_id` to an image with nodeadm, kubelet and the required runtime installed. The module supplies the API endpoint, CA, service CIDR and cluster name in a NodeConfig part. The script is optional in either case. Keep credentials out of user data and leave kubelet startup to the image. Use `root_device_name` for a different root mapping and `kms_key_arn` for a customer-managed disk key. Grant the Auto Scaling service-linked role access to that key. [EKS launch templates](https://docs.aws.amazon.com/eks/latest/userguide/launch-templates.html)

## Pin versions and scope access

Select versions for the cluster's Kubernetes minor version and region. Check the configuration schema for each pinned version before setting `configuration_json`.

```bash
aws eks describe-addon-versions --kubernetes-version "$KUBERNETES_VERSION" --addon-name aws-ebs-csi-driver
aws eks describe-addon-configuration --addon-name aws-ebs-csi-driver --addon-version "$EBS_VERSION"
```

For example, in a workload root with existing role and version inputs, add these arguments to the EKS module call.

```hcl
manage_pod_identity_agent = true
platform_addons = {
  aws-ebs-csi-driver = {
    version  = var.ebs_version
    role_arn = var.ebs_role_arn
  }
}
```

The module accepts `aws-efs-csi-driver`, `aws-mountpoint-s3-csi-driver` and, with managed nodes, `aws-ebs-csi-driver`, `vpc-cni`, `kube-proxy` and `coredns`. Each CSI driver requires its own role. Use `adopt_existing = true` only after reviewing the configuration of a self-managed installation. Import an existing EKS-managed add-on into state before managing it here.

Use `access_entries` for additional IAM principals with an EKS access policy. Set `namespaces` for namespace scope. Omitting it grants cluster scope. Give each principal one owner across the workload and registration states.

## Bootstrap applications through Argo CD

Apply each Argo CD Application manually against the **management cluster**. Argo CD then reconciles the chart on the destination in the manifest. For an existing root Application, add the child manifests to its Git source instead of applying them twice. Use a single owner for each Application.

For automated onboarding, the [registration root](../examples.d/automated/registration/) writes the cluster Secret directly. For declarative onboarding, prepare the [management bootstrap](../examples.d/management/) ESO identity with `eso.namespace` and `eso.account_name` set to `external-secrets`. Grant read access to the exact metadata secrets and any required KMS keys. Apply the [ESO Application](../examples.d/management/gitops/external-secrets.yaml) if ESO is missing.

```bash
kubectl --context "$MANAGEMENT_CONTEXT" apply -f examples.d/management/gitops/external-secrets.yaml
kubectl --context "$MANAGEMENT_CONTEXT" wait --for=condition=Established --timeout=180s \
  crd/externalsecrets.external-secrets.io crd/secretstores.external-secrets.io
```

Wait for the Application to be healthy before Argo CD syncs the [registration overlay](../examples.d/declarative/gitops/). ESO then writes the cluster Secret.

After registration, configure the [load balancer Application](../examples.d/workload/gitops/aws-load-balancer-controller.yaml). Replace the Application name, destination name, cluster name, region and VPC ID. Use the same cluster name as the registration Secret. Allow the chart repositories, destinations and required cluster-scoped resources in the Argo CD project. A namespace-only registration cannot install the controller's CRDs and cluster roles. Use an appropriately authorized platform registration for this step.

The workload root can create the controller role from an existing IAM policy with the permissions for the pinned controller version. Alternatively, supply `role_arn` instead of `policy_arn`.

```hcl
manage_pod_identity_agent = true
controller_identities = {
  load_balancer = {
    namespace       = "kube-system"
    service_account = "aws-load-balancer-controller"
    policy_arn      = "arn:aws:iam::111122223333:policy/example-load-balancer"
  }
}
```

The Application leaves the Service mutator disabled. Select `service.k8s.aws/nlb` explicitly for NLB Services and `alb` for Ingress. Keep the native load balancer on Auto Mode unless you need a separate controller. Use one installation method per controller. [AWS Load Balancer Controller](https://docs.aws.amazon.com/eks/latest/userguide/lbc-helm.html)

Apply the configured Application to the management cluster. Its destination is the registered workload cluster.

```bash
kubectl --context "$MANAGEMENT_CONTEXT" apply -f examples.d/workload/gitops/aws-load-balancer-controller.yaml
```

The [workload applications](../examples.d/workload/gitops/) also include ExternalDNS, metrics-server and cert-manager. Apply individual manifests after setting the destination and unique Application name. For ExternalDNS, set the domain filter and TXT owner ID, then bind `external-dns/external-dns` to a role scoped to the intended hosted zones using `controller_identities`. Check for an existing installation before adopting any of these applications. If a previous release manages an EKS add-on for the same software, plan the ownership transfer before applying the Argo CD Application.

For Cluster Autoscaler, use a separate association and a compatible controller version scoped to the managed groups. Coordinate Terraform's desired size with the autoscaler.

## Resolve a private API across VPCs

1. In the workload VPC, set `private_dns.direction` to `INBOUND`. Provide the VPC ID, two or more subnets in distinct Availability Zones and security groups allowing DNS from the management network.
2. In the management VPC, set `direction` to `OUTBOUND` on its own EKS root. Map the exact workload API hostname to the inbound `private_dns.addresses` in `forwarding_rules`. Use the hostname without the URL scheme. The module associates the rules with the supplied management VPC.
3. Allow TCP and UDP port 53 between the resolvers. Verify DNS resolution from the management network and separately verify routing and TCP 443 access to the private API before registration.

Reuse shared resolvers through their existing owner where available. Resolver endpoints incur hourly and query charges. [Route 53 Resolver](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resolver-forwarding-inbound-queries.html)
