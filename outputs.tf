output "cluster" {
  description = "Connection metadata to pass into a separate registration stack."
  value = {
    name                  = aws_eks_cluster.this.name
    server                = aws_eks_cluster.this.endpoint
    certificate_authority = aws_eks_cluster.this.certificate_authority[0].data
  }
}
