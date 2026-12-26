data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "AWS"
      identifiers = [var.management_role_arn]
    }
  }
}

resource "aws_iam_role" "this" {
  name               = var.role_name
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

# #region target-access
resource "aws_eks_access_entry" "argocd" {
  cluster_name  = var.cluster.name
  principal_arn = aws_iam_role.this.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "argocd" {
  cluster_name  = aws_eks_access_entry.argocd.cluster_name
  principal_arn = aws_eks_access_entry.argocd.principal_arn
  policy_arn    = var.access_policy_arn

  access_scope {
    type       = length(var.namespaces) > 0 ? "namespace" : "cluster"
    namespaces = length(var.namespaces) > 0 ? var.namespaces : null
  }
}
# #endregion target-access

# #region publish-metadata
resource "aws_secretsmanager_secret" "cluster" {
  count      = var.metadata_secret == null ? 0 : 1
  name       = var.metadata_secret.name
  kms_key_id = var.metadata_secret.kms_key_id
}

resource "aws_secretsmanager_secret_version" "cluster" {
  count     = var.metadata_secret == null ? 0 : 1
  secret_id = aws_secretsmanager_secret.cluster[0].id
  secret_string = jsonencode({
    name       = var.cluster.name
    endpoint   = var.cluster.server
    ca         = var.cluster.certificate_authority
    role_arn   = aws_iam_role.this.arn
    namespaces = join(",", sort(tolist(var.namespaces)))
  })

  depends_on = [aws_eks_access_policy_association.argocd]
}
# #endregion publish-metadata
