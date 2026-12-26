# EKS platform services

Start with the [automated](../examples.d/automated/workload/) or [declarative](../examples.d/declarative/workload/) workload. Add the inputs below to that root. Each service is opt-in. The cluster and node roles, controller roles, VPC and subnets come from the caller.

## Choose compute and add-ons

| Compute | Cluster DNS and networking | Storage and load balancing |
| --- | --- | --- |
| Auto Mode only | Set `auto_mode` and leave `node_groups` empty. EKS supplies CoreDNS, networking and Pod Identity. | Use native block storage and load balancing. |
| Managed groups | Set `node_groups`. Decide who manages CoreDNS, VPC CNI, kube-proxy and the Pod Identity Agent. | Add the EBS CSI driver for EBS volumes. Install AWS Load Balancer Controller for ALB and NLB workloads. |
| Mixed | Set both inputs. Cover the conventional nodes with the managed group dependencies, including the agent. | Choose explicit storage and load balancer classes for each workload. Check controller ownership before enabling both paths. |

[EKS add-ons](https://docs.aws.amazon.com/eks/latest/userguide/eks-add-ons.html) · [Auto Mode networking](https://docs.aws.amazon.com/eks/latest/userguide/auto-networking.html)

Managed groups can reference an existing `launch_template = { id = "lt-0123456789abcdef0", version = 4 }` and set `max_unavailable = 1` for rolling updates. Put custom AMIs, bootstrap scripts, encrypted disks and instance metadata settings in the launch template. Leave instance type selection to the node group. Review replacement before adding a launch template to an existing group.

## Pin versions and scope access

Select versions for the cluster's Kubernetes minor version and region. Check the configuration schema for each pinned version before setting `configuration_json`.

```bash
aws eks describe-addon-versions --kubernetes-version "$KUBERNETES_VERSION" --addon-name external-dns
aws eks describe-addon-configuration --addon-name external-dns --addon-version "$EXTERNAL_DNS_VERSION"
```

For example, in a workload root with existing role and version inputs, add these arguments to the EKS module call.

```hcl
manage_pod_identity_agent = true
platform_addons = {
  external-dns = {
    version            = var.external_dns_version
    role_arn           = var.external_dns_role_arn
    configuration_json = jsonencode({ domainFilters = ["example.org"] })
  }
  metrics-server = { version = var.metrics_server_version }
}
```

ExternalDNS manages records in hosted zones. CoreDNS resolves names inside Kubernetes. Limit the ExternalDNS role to the required zones. The module also accepts `cert-manager`, `aws-efs-csi-driver`, `aws-mountpoint-s3-csi-driver` and, with managed nodes, `aws-ebs-csi-driver`, `vpc-cni`, `kube-proxy` and `coredns`. Each CSI driver requires its own role. Use `adopt_existing = true` only after reviewing the configuration of a self-managed installation. Import an existing EKS-managed add-on into state before managing it here.

Use `access_entries` for additional IAM principals with an EKS access policy. Set `namespaces` for namespace scope. Omitting it grants cluster scope. Give each principal one owner across the workload and registration states.

## Install controllers

The `controller_identities` map binds a caller-managed role to a namespace and service account. Use roles trusted by EKS Pod Identity and grant each controller only the required permissions. Install the controllers separately through GitOps or Helm.

For declarative registration, use the [management bootstrap](../examples.d/management/) ESO identity on the management cluster. Match the chart's namespace and service account to that association. Install the CRDs before applying the [registration overlay](../examples.d/declarative/gitops/). For a separate workload ESO installation, use a distinct role with access to that workload's secrets.

```bash
helm upgrade --install external-secrets external-secrets \
  --repo https://charts.external-secrets.io --version "$ESO_VERSION" \
  --namespace external-secrets --create-namespace \
  --set installCRDs=true --set serviceAccount.name=external-secrets --wait
```

For conventional nodes, bind `kube-system/aws-load-balancer-controller` to a scoped role and supply the cluster, VPC and region to the controller. On Auto Mode use the native integration unless a workload explicitly needs the separate controller.

```bash
helm upgrade --install aws-load-balancer-controller aws-load-balancer-controller \
  --repo https://aws.github.io/eks-charts --version "$LBC_VERSION" \
  --namespace kube-system --set serviceAccount.name=aws-load-balancer-controller \
  --set clusterName="$CLUSTER_NAME" --set region="$AWS_REGION" --set vpcId="$VPC_ID" --wait
```

For Cluster Autoscaler, use a separate association and a compatible controller version scoped to the managed groups. Coordinate Terraform's desired size with the autoscaler.

[ESO installation](https://external-secrets.io/latest/introduction/getting-started/) · [AWS Load Balancer Controller](https://docs.aws.amazon.com/eks/latest/userguide/lbc-helm.html)

## Resolve a private API across VPCs

1. In the workload VPC, set `private_dns.direction` to `INBOUND`. Provide the VPC ID, two or more subnets in distinct Availability Zones and security groups allowing DNS from the management network.
2. In the management VPC, set `direction` to `OUTBOUND` on its own EKS root. Map the exact workload API hostname to the inbound `private_dns.addresses` in `forwarding_rules`. Use the hostname without the URL scheme. The module associates the rules with the supplied management VPC.
3. Allow TCP and UDP port 53 between the resolvers. Verify DNS resolution from the management network and separately verify routing and TCP 443 access to the private API before registration.

Reuse shared resolvers through their existing owner where available. Resolver endpoints incur hourly and query charges. [Route 53 Resolver](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resolver-forwarding-inbound-queries.html)
