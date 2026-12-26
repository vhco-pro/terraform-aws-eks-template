output "cluster" {
  description = "Connection metadata to pass into a separate registration stack."
  value = {
    name                  = aws_eks_cluster.this.name
    server                = aws_eks_cluster.this.endpoint
    certificate_authority = aws_eks_cluster.this.certificate_authority[0].data
  }
}

output "role_arns" {
  description = "Effective roles for the cluster, Auto Mode and managed node groups."
  value = {
    cluster = local.cluster_role_arn
    auto    = local.auto_role_arn
    managed = local.managed_role_arns
  }
}

output "private_dns" {
  description = "Resolver endpoint and addresses for the other VPC. Null when private DNS forwarding is disabled."
  value = var.private_dns == null ? null : {
    endpoint_id = aws_route53_resolver_endpoint.private_api[var.private_dns.direction].id
    addresses   = sort([for address in aws_route53_resolver_endpoint.private_api[var.private_dns.direction].ip_address : address.ip])
    rules       = { for hostname, rule in aws_route53_resolver_rule.private_api : hostname => rule.id }
  }
}
