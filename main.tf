locals {
  auto_enabled = var.auto_mode != null
}

# EKS encrypts Kubernetes API data with an AWS-owned key from 1.28 onward.
# AWS-0039 checks for an explicit customer key and does not model this default.
#trivy:ignore:AVD-AWS-0039:exp:2027-03-16
resource "aws_eks_cluster" "this" {
  name                          = var.name
  version                       = var.kubernetes_version
  role_arn                      = var.cluster_role_arn
  bootstrap_self_managed_addons = !local.auto_enabled
  enabled_cluster_log_types = coalesce(
    var.enabled_cluster_log_types,
    toset(["api", "audit", "authenticator", "controllerManager", "scheduler"])
  )
  tags = var.tags

  dynamic "encryption_config" {
    for_each = var.kms_key_arn == null ? [] : [var.kms_key_arn]
    content {
      provider {
        key_arn = encryption_config.value
      }

      resources = ["secrets"]
    }
  }

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = false
  }

  vpc_config {
    subnet_ids              = var.subnet_ids
    security_group_ids      = var.security_group_ids
    endpoint_private_access = true
    endpoint_public_access  = length(var.public_endpoint_cidrs) > 0
    public_access_cidrs     = length(var.public_endpoint_cidrs) > 0 ? var.public_endpoint_cidrs : null
  }

  compute_config {
    enabled       = local.auto_enabled
    node_role_arn = try(var.auto_mode.node_role_arn, null)
    node_pools    = try(var.auto_mode.node_pools, null)
  }

  kubernetes_network_config {
    elastic_load_balancing {
      enabled = local.auto_enabled
    }
  }

  storage_config {
    block_storage {
      enabled = local.auto_enabled
    }
  }

  lifecycle {
    precondition {
      condition     = local.auto_enabled || length(var.node_groups) > 0
      error_message = "Configure Auto Mode, at least one managed node group, or both."
    }
  }
}

resource "aws_eks_node_group" "this" {
  for_each = var.node_groups

  cluster_name    = aws_eks_cluster.this.name
  node_group_name = each.key
  node_role_arn   = each.value.node_role_arn
  subnet_ids      = each.value.subnet_ids
  instance_types  = each.value.instance_types
  capacity_type   = each.value.capacity_type
  tags            = var.tags

  dynamic "launch_template" {
    for_each = each.value.launch_template[*]
    content {
      id      = launch_template.value.id
      version = tostring(launch_template.value.version)
    }
  }

  dynamic "update_config" {
    for_each = each.value.max_unavailable[*]
    content {
      max_unavailable = update_config.value
    }
  }

  scaling_config {
    min_size     = each.value.min_size
    desired_size = each.value.desired_size
    max_size     = each.value.max_size
  }
}

resource "aws_eks_addon" "pod_identity" {
  count = var.manage_pod_identity_agent && length(var.node_groups) > 0 ? 1 : 0

  cluster_name = aws_eks_cluster.this.name
  addon_name   = "eks-pod-identity-agent"
  tags         = var.tags
}
