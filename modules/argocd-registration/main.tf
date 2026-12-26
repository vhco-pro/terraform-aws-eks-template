# #region cluster-secret
resource "kubernetes_secret_v1" "cluster" {
  metadata {
    name      = "cluster-${var.target.name}"
    namespace = var.namespace
    labels = merge(var.labels, {
      "argocd.argoproj.io/secret-type" = "cluster"
    })
  }

  type = "Opaque"
  data = merge({
    name   = var.target.name
    server = var.target.server
    config = jsonencode({
      awsAuthConfig = {
        clusterName = var.target.name
        roleARN     = var.target.role_arn
      }
      tlsClientConfig = {
        insecure = false
        caData   = var.target.certificate_authority
      }
    })
    }, length(var.target.namespaces) == 0 ? {} : {
    namespaces = join(",", sort(tolist(var.target.namespaces)))
  })
}
# #endregion cluster-secret
