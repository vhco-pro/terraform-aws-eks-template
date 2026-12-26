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

module "argocd_management" {
  source           = "../../modules/argocd-management"
  cluster_name     = var.management_cluster_name
  role_name        = var.argocd_role_name
  target_role_arns = var.target_role_arns
  eso              = var.eso
}

output "management_role_arn" {
  value = module.argocd_management.role_arn
}
