data "aws_partition" "current" {}

locals {
  role_policies = {
    cluster = concat(["AmazonEKSClusterPolicy"], local.auto_enabled ? [
      "AmazonEKSComputePolicy", "AmazonEKSBlockStoragePolicyV2", "AmazonEKSLoadBalancingPolicy", "AmazonEKSNetworkingPolicy"
    ] : [])
    auto    = ["AmazonEKSWorkerNodeMinimalPolicy", "AmazonEC2ContainerRegistryPullOnly"]
    managed = ["AmazonEKSWorkerNodePolicy", "AmazonEC2ContainerRegistryPullOnly", "AmazonEKS_CNI_Policy"]
  }
  create_roles = {
    cluster = var.cluster_role_arn == null
    auto    = local.auto_enabled && try(var.auto_mode.node_role_arn, null) == null
    managed = anytrue([for group in values(var.node_groups) : group.node_role_arn == null])
  }
  generated_roles = { for key, policies in local.role_policies : key => policies if var.create_iam_roles && local.create_roles[key] }
  attachments = merge([
    for role, policies in local.generated_roles : {
      for policy in policies : "${role}/${policy}" => { role = role, policy = policy }
    }
  ]...)
  cluster_role_arn = var.cluster_role_arn != null ? var.cluster_role_arn : try(aws_iam_role.compute["cluster"].arn, null)
  auto_role_arn    = !local.auto_enabled ? null : (var.auto_mode.node_role_arn != null ? var.auto_mode.node_role_arn : try(aws_iam_role.compute["auto"].arn, null))
  managed_role_arns = {
    for key, group in var.node_groups : key => group.node_role_arn != null ? group.node_role_arn : try(aws_iam_role.compute["managed"].arn, null)
  }
}

resource "aws_iam_role" "compute" {
  for_each    = local.generated_roles
  name_prefix = "${substr(var.name, 0, 24)}-${each.key}-"
  tags        = var.tags
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = each.key == "cluster" && local.auto_enabled ? ["sts:AssumeRole", "sts:TagSession"] : ["sts:AssumeRole"]
      Principal = { Service = "${each.key == "cluster" ? "eks" : "ec2"}.${data.aws_partition.current.dns_suffix}" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "compute" {
  for_each   = local.attachments
  role       = aws_iam_role.compute[each.value.role].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/${each.value.policy}"
}

resource "aws_iam_role" "controller" {
  for_each    = { for key, identity in var.controller_identities : key => identity if identity.policy_arn != null }
  name_prefix = "${substr(var.name, 0, 24)}-pod-"
  tags        = var.tags
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = ["sts:AssumeRole", "sts:TagSession"]
      Principal = { Service = "pods.eks.amazonaws.com" }
      Condition = {
        StringEquals = {
          "aws:RequestTag/eks-cluster-name"           = var.name
          "aws:RequestTag/kubernetes-namespace"       = each.value.namespace
          "aws:RequestTag/kubernetes-service-account" = each.value.service_account
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "controller" {
  for_each   = aws_iam_role.controller
  role       = each.value.name
  policy_arn = var.controller_identities[each.key].policy_arn
}
