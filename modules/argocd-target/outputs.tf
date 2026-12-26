output "registration" {
  description = "Connection parameters for the automated registration stage."
  value = merge(var.cluster, {
    role_arn   = aws_iam_role.this.arn
    namespaces = var.namespaces
  })
  depends_on = [aws_eks_access_policy_association.argocd]
}
