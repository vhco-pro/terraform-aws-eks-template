locals {
  # Auto Mode supplies these capabilities on its own nodes. A mixed cluster
  # still needs the add-ons for workloads on conventional managed nodes.
  managed_node_addons = toset(["vpc-cni", "kube-proxy", "coredns", "aws-ebs-csi-driver"])
  addon_accounts = {
    aws-ebs-csi-driver           = "ebs-csi-controller-sa"
    aws-efs-csi-driver           = "efs-csi-controller-sa"
    aws-mountpoint-s3-csi-driver = "s3-csi-driver-sa"
    external-dns                 = "external-dns"
  }
}

resource "aws_eks_addon" "platform" {
  for_each = var.platform_addons

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.key
  addon_version               = each.value.version
  configuration_values        = each.value.configuration_json
  resolve_conflicts_on_create = each.value.adopt_existing ? "OVERWRITE" : "NONE"
  resolve_conflicts_on_update = "PRESERVE"
  tags                        = var.tags

  dynamic "pod_identity_association" {
    for_each = each.value.role_arn == null ? [] : [each.value.role_arn]
    content {
      role_arn        = pod_identity_association.value
      service_account = local.addon_accounts[each.key]
    }
  }

  lifecycle {
    precondition {
      condition     = length(var.node_groups) > 0 || !contains(local.managed_node_addons, each.key)
      error_message = "Auto Mode alone supplies networking, CoreDNS and EBS. Request these add-ons only with managed nodes."
    }
    precondition {
      condition     = (each.value.role_arn != null) == contains(keys(local.addon_accounts), each.key)
      error_message = "Supply a Pod Identity role for ExternalDNS and the CSI drivers only."
    }
  }

  depends_on = [aws_eks_node_group.this, aws_eks_addon.pod_identity]
}

resource "aws_eks_pod_identity_association" "controller" {
  for_each = var.controller_identities

  cluster_name    = aws_eks_cluster.this.name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = each.value.role_arn != null ? each.value.role_arn : aws_iam_role.controller[each.key].arn
  tags            = var.tags

  depends_on = [aws_eks_addon.pod_identity, aws_iam_role_policy_attachment.controller]
}

resource "aws_eks_access_entry" "principal" {
  for_each = var.access_entries

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value.principal_arn
  type          = "STANDARD"
  tags          = var.tags
}

resource "aws_eks_access_policy_association" "principal" {
  for_each = var.access_entries

  cluster_name  = aws_eks_access_entry.principal[each.key].cluster_name
  principal_arn = aws_eks_access_entry.principal[each.key].principal_arn
  policy_arn    = each.value.policy_arn

  access_scope {
    type       = length(each.value.namespaces) == 0 ? "cluster" : "namespace"
    namespaces = length(each.value.namespaces) == 0 ? null : each.value.namespaces
  }
}
