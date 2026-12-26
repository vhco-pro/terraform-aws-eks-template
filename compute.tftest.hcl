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
  cluster_role_arn   = "arn:aws:iam::111122223333:role/example-eks-cluster"
}

run "managed_node_groups" {
  command = plan

  variables {
    manage_pod_identity_agent = true
    node_groups = {
      general = {
        node_role_arn  = "arn:aws:iam::111122223333:role/example-eks-managed"
        subnet_ids     = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
        instance_types = ["m7i.large"]
        min_size       = 1
        desired_size   = 1
        max_size       = 3
        create_timeout = "90m"
      }
    }
  }

  assert {
    condition = (
      !aws_eks_cluster.this.compute_config[0].enabled &&
      !aws_eks_cluster.this.storage_config[0].block_storage[0].enabled &&
      !aws_eks_cluster.this.kubernetes_network_config[0].elastic_load_balancing[0].enabled &&
      length(aws_eks_node_group.this) == 1 &&
      aws_eks_node_group.this["general"].timeouts.create == "90m" &&
      length(aws_eks_addon.pod_identity) == 1
    )
    error_message = "Conventional EKS must leave Auto Mode disabled and configure the requested group and agent."
  }

  assert {
    condition = (
      aws_eks_cluster.this.enabled_cluster_log_types == toset(["api", "audit", "authenticator", "controllerManager", "scheduler"]) &&
      length(aws_eks_cluster.this.encryption_config) == 0
    )
    error_message = "EKS must enable all control-plane logs by default and use the AWS-owned encryption key when no customer key is supplied."
  }
}

run "reject_invalid_node_creation_timeout" {
  command = plan
  variables {
    node_groups = {
      general = {
        node_role_arn  = "arn:aws:iam::111122223333:role/example-eks-managed"
        subnet_ids     = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
        instance_types = ["m7i.large"]
        min_size       = 1
        desired_size   = 1
        max_size       = 3
        create_timeout = "0m"
      }
    }
  }
  expect_failures = [var.node_groups]
}

run "auto_mode" {
  command = plan

  variables {
    enabled_cluster_log_types = ["api", "audit"]
    kms_key_arn               = "arn:aws:kms:eu-west-1:111122223333:key/12345678-1234-1234-1234-123456789012"
    auto_mode = {
      node_role_arn = "arn:aws:iam::111122223333:role/example-eks-auto"
    }
  }

  assert {
    condition = (
      aws_eks_cluster.this.compute_config[0].enabled &&
      aws_eks_cluster.this.storage_config[0].block_storage[0].enabled &&
      aws_eks_cluster.this.kubernetes_network_config[0].elastic_load_balancing[0].enabled &&
      !aws_eks_cluster.this.bootstrap_self_managed_addons &&
      length(aws_eks_node_group.this) == 0 &&
      length(aws_eks_addon.pod_identity) == 0
    )
    error_message = "Auto Mode must enable compute, storage and load balancing together."
  }

  assert {
    condition = (
      aws_eks_cluster.this.enabled_cluster_log_types == toset(["api", "audit"]) &&
      one(aws_eks_cluster.this.encryption_config).provider[0].key_arn == var.kms_key_arn &&
      one(aws_eks_cluster.this.encryption_config).resources == toset(["secrets"])
    )
    error_message = "EKS must use the requested log types and the supplied KMS key."
  }
}

run "mixed_compute" {
  command = plan

  variables {
    enabled_cluster_log_types = []
    auto_mode = {
      node_role_arn = "arn:aws:iam::111122223333:role/example-eks-auto"
    }
    node_groups = {
      general = {
        node_role_arn  = "arn:aws:iam::111122223333:role/example-eks-managed"
        subnet_ids     = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
        instance_types = ["m7i.large"]
        min_size       = 1
        desired_size   = 1
        max_size       = 3
      }
    }
  }

  assert {
    condition     = aws_eks_cluster.this.compute_config[0].enabled && length(aws_eks_node_group.this) == 1
    error_message = "EKS Auto Mode and managed node groups must be independently configurable."
  }

  assert {
    condition     = length(aws_eks_cluster.this.enabled_cluster_log_types) == 0
    error_message = "An explicit empty log set must disable CloudWatch export."
  }
}


run "reject_unsupported_kubernetes_version" {
  command = plan

  variables {
    kubernetes_version = "1.27"
  }

  expect_failures = [var.kubernetes_version]
}

run "reject_invalid_protection_inputs" {
  command = plan

  variables {
    enabled_cluster_log_types = ["unsupported"]
    kms_key_arn               = "arn:aws:kms:eu-west-1:111122223333:alias/example"
  }

  expect_failures = [var.enabled_cluster_log_types, var.kms_key_arn]
}
