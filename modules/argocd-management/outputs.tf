output "role_arn" {
  description = "IAM role that workload clusters should trust."
  value       = aws_iam_role.pod["argocd"].arn
}
