mock_provider "aws" {
  mock_resource "aws_eks_cluster" {
    defaults = {
      certificate_authority = [{ data = "Zml4dHVyZS1jYQ==" }]
    }
  }
}

variables {
  name               = "example-eks"
  kubernetes_version = "1.34"
  subnet_ids         = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
  cluster_role_arn   = "arn:aws:iam::111122223333:role/example-cluster"
  node_groups = {
    general = {
      node_role_arn   = "arn:aws:iam::111122223333:role/example-nodes"
      subnet_ids      = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
      instance_types  = ["m7i.large"]
      min_size        = 1
      desired_size    = 1
      max_size        = 3
      launch_template = { id = "lt-0123456789abcdef0", version = 4 }
      max_unavailable = 1
    }
  }
}

run "managed_services" {
  command = plan
  variables {
    manage_pod_identity_agent = true
    platform_addons = {
      coredns = { version = "v1.12.0-eksbuild.1", adopt_existing = true }
      external-dns = {
        version            = "v0.16.0-eksbuild.1"
        role_arn           = "arn:aws:iam::111122223333:role/example-dns"
        configuration_json = jsonencode({ domainFilters = ["example.org"] })
      }
      aws-ebs-csi-driver = {
        version  = "v1.40.0-eksbuild.1"
        role_arn = "arn:aws:iam::111122223333:role/example-ebs"
      }
    }
    controller_identities = {
      eso = {
        namespace       = "external-secrets"
        service_account = "external-secrets"
        role_arn        = "arn:aws:iam::111122223333:role/example-eso"
      }
      load_balancer = {
        namespace       = "kube-system"
        service_account = "aws-load-balancer-controller"
        role_arn        = "arn:aws:iam::111122223333:role/example-lbc"
      }
    }
    access_entries = {
      viewer = {
        principal_arn = "arn:aws:iam::111122223333:role/example-reader"
        policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"
        namespaces    = ["demo"]
      }
    }
  }
  assert {
    condition     = aws_eks_node_group.this["general"].launch_template[0].version == "4" && aws_eks_node_group.this["general"].update_config[0].max_unavailable == 1
    error_message = "Managed nodes must use the pinned launch template and rolling update limit."
  }
  assert {
    condition = (
      aws_eks_addon.platform["coredns"].resolve_conflicts_on_create == "OVERWRITE" &&
      one(aws_eks_addon.platform["external-dns"].pod_identity_association).service_account == "external-dns" &&
      jsondecode(aws_eks_addon.platform["external-dns"].configuration_values).domainFilters[0] == "example.org" &&
      one(aws_eks_addon.platform["aws-ebs-csi-driver"].pod_identity_association).service_account == "ebs-csi-controller-sa"
    )
    error_message = "Managed add-ons must retain the requested service accounts and DNS filters."
  }
  assert {
    condition = (
      aws_eks_pod_identity_association.controller["eso"].namespace == "external-secrets" &&
      aws_eks_pod_identity_association.controller["load_balancer"].service_account == "aws-load-balancer-controller" &&
      aws_eks_access_policy_association.principal["viewer"].access_scope[0].type == "namespace"
    )
    error_message = "Controller identities and namespace-scoped access must be independent."
  }
}

run "auto_only" {
  command = plan
  variables {
    manage_pod_identity_agent = true
    node_groups               = {}
    auto_mode                 = { node_role_arn = "arn:aws:iam::111122223333:role/example-auto" }
    platform_addons = {
      metrics-server = { version = "v0.7.0-eksbuild.1" }
      cert-manager   = { version = "v1.15.0-eksbuild.1" }
    }
  }
  assert {
    condition     = length(aws_eks_addon.platform) == 2 && length(aws_eks_addon.pod_identity) == 0 && aws_eks_cluster.this.kubernetes_network_config[0].elastic_load_balancing[0].enabled
    error_message = "Auto Mode must retain its built-in load balancing and identity agent."
  }
}

run "mixed_node_addons" {
  command = plan
  variables {
    auto_mode                 = { node_role_arn = "arn:aws:iam::111122223333:role/example-auto" }
    manage_pod_identity_agent = true
    platform_addons = {
      vpc-cni    = { version = "v1.19.0-eksbuild.1" }
      kube-proxy = { version = "v1.34.0-eksbuild.1" }
      coredns    = { version = "v1.12.0-eksbuild.1" }
    }
  }
  assert {
    condition     = length(aws_eks_addon.platform) == 3 && length(aws_eks_addon.pod_identity) == 1
    error_message = "Mixed clusters can provision the managed node dependencies explicitly."
  }
}

run "reject_redundant_auto_mode_addons" {
  command = plan
  variables {
    node_groups     = {}
    auto_mode       = { node_role_arn = "arn:aws:iam::111122223333:role/example-auto" }
    platform_addons = { coredns = { version = "v1.12.0-eksbuild.1" } }
  }
  expect_failures = [aws_eks_addon.platform["coredns"]]
}

run "forward_private_api_dns" {
  command = plan
  variables {
    private_dns = {
      direction          = "OUTBOUND"
      vpc_id             = "vpc-0123456789abcdef0"
      subnet_ids         = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
      security_group_ids = ["sg-0123456789abcdef0"]
      forwarding_rules   = { "api.example.org" = ["10.0.1.10", "10.0.2.10"] }
    }
  }
  assert {
    condition     = aws_route53_resolver_endpoint.private_api["OUTBOUND"].direction == "OUTBOUND" && length(aws_route53_resolver_rule.private_api["api.example.org"].target_ip) == 2 && length(aws_route53_resolver_rule_association.private_api) == 1
    error_message = "The management VPC must forward only the supplied API hostname to the two workload resolver addresses."
  }
}

run "reject_inbound_forwarding" {
  command = plan
  variables {
    private_dns = {
      direction          = "INBOUND"
      vpc_id             = "vpc-0123456789abcdef0"
      subnet_ids         = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
      security_group_ids = ["sg-0123456789abcdef0"]
      forwarding_rules   = { "api.example.org" = ["10.0.1.10", "10.0.2.10"] }
    }
  }
  expect_failures = [var.private_dns]
}
