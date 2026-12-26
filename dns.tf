# The workload VPC can expose an inbound resolver. A management VPC can
# forward the exact private API hostname to that resolver over its own endpoint.
resource "aws_route53_resolver_endpoint" "private_api" {
  for_each = var.private_dns == null ? {} : { (var.private_dns.direction) = var.private_dns }

  name               = "${var.name}-${lower(each.key)}"
  direction          = each.key
  security_group_ids = each.value.security_group_ids
  tags               = var.tags

  dynamic "ip_address" {
    for_each = each.value.subnet_ids
    content {
      subnet_id = ip_address.value
    }
  }
}

resource "aws_route53_resolver_rule" "private_api" {
  for_each = var.private_dns == null ? {} : var.private_dns.forwarding_rules

  domain_name          = each.key
  rule_type            = "FORWARD"
  resolver_endpoint_id = aws_route53_resolver_endpoint.private_api["OUTBOUND"].id
  tags                 = var.tags

  dynamic "target_ip" {
    for_each = each.value
    content {
      ip   = target_ip.value
      port = 53
    }
  }
}

resource "aws_route53_resolver_rule_association" "private_api" {
  for_each = aws_route53_resolver_rule.private_api

  resolver_rule_id = each.value.id
  vpc_id           = var.private_dns.vpc_id
}
