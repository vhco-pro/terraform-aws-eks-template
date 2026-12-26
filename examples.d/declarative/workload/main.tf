terraform {
  required_version = ">= 1.7"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }
}

provider "aws" {
  region = var.region
}

module "eks" {
  source                    = "../../.."
  name                      = var.cluster_name
  kubernetes_version        = var.kubernetes_version
  enabled_cluster_log_types = var.enabled_cluster_log_types
  kms_key_arn               = var.kms_key_arn
  subnet_ids                = var.subnet_ids
  create_iam_roles          = var.create_iam_roles
  cluster_role_arn          = var.cluster_role_arn
  auto_mode                 = var.auto_mode
  node_groups               = var.node_groups
  manage_pod_identity_agent = var.manage_pod_identity_agent
  platform_addons           = var.platform_addons
  controller_identities     = var.controller_identities
  access_entries            = var.access_entries
  private_dns               = var.private_dns
}

# #region onboarding
module "argocd_target" {
  source              = "../../../modules/argocd-target"
  cluster             = module.eks.cluster
  management_role_arn = var.management_role_arn
  role_name           = var.target_role_name
  access_policy_arn   = var.access_policy_arn
  namespaces          = var.target_namespaces
  metadata_secret     = { name = "argocd-clusters/${var.cluster_name}" }
}
# #endregion onboarding

output "private_dns" {
  value = module.eks.private_dns
}
