locals {
  pod_roles = merge(
    {
      argocd = {
        role_name = var.role_name
        namespace = var.namespace
        accounts  = var.service_accounts
      }
    },
    var.eso == null ? {} : {
      eso = {
        role_name = var.eso.role_name
        namespace = var.eso.namespace
        accounts  = toset([var.eso.account_name])
      }
    }
  )
  associations = merge([
    for role, settings in local.pod_roles : {
      for account in settings.accounts :
      "${role}/${account}" => { role = role, namespace = settings.namespace, account = account }
    }
  ]...)
}

data "aws_iam_policy_document" "pod_trust" {
  for_each = local.pod_roles

  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/eks-cluster-name"
      values   = [var.cluster_name]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-namespace"
      values   = [each.value.namespace]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-service-account"
      values   = each.value.accounts
    }
  }
}

resource "aws_iam_role" "pod" {
  for_each           = local.pod_roles
  name               = each.value.role_name
  assume_role_policy = data.aws_iam_policy_document.pod_trust[each.key].json
}

# #region assume-target
data "aws_iam_policy_document" "assume_target" {
  statement {
    actions   = ["sts:AssumeRole", "sts:TagSession"]
    resources = var.target_role_arns
  }
}

resource "aws_iam_role_policy" "assume_target" {
  name   = "assume-argocd-targets"
  role   = aws_iam_role.pod["argocd"].name
  policy = data.aws_iam_policy_document.assume_target.json
}
# #endregion assume-target

data "aws_iam_policy_document" "eso" {
  count = var.eso == null ? 0 : 1

  statement {
    actions   = ["secretsmanager:DescribeSecret", "secretsmanager:GetSecretValue"]
    resources = var.eso.secret_arns
  }

  dynamic "statement" {
    for_each = length(var.eso.kms_key_arns) > 0 ? [var.eso.kms_key_arns] : []
    content {
      actions   = ["kms:Decrypt"]
      resources = statement.value
    }
  }
}

resource "aws_iam_role_policy" "eso" {
  count  = var.eso == null ? 0 : 1
  name   = "read-cluster-metadata"
  role   = aws_iam_role.pod["eso"].name
  policy = data.aws_iam_policy_document.eso[0].json
}

# #region pod-identity-association
resource "aws_eks_pod_identity_association" "this" {
  for_each        = local.associations
  cluster_name    = var.cluster_name
  namespace       = each.value.namespace
  service_account = each.value.account
  role_arn        = aws_iam_role.pod[each.value.role].arn
}
# #endregion pod-identity-association
