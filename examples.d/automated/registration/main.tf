terraform {
  required_version = ">= 1.7"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "3.6.0"
    }
  }
}

# #region management-provider
provider "kubernetes" {
  config_path    = var.management_kubeconfig_path
  config_context = var.management_context
}

module "argocd_registration" {
  source = "../../../modules/argocd-registration"
  target = var.target
}
# #endregion management-provider
