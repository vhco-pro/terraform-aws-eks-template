mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = { partition = "aws", dns_suffix = "amazonaws.com" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::111122223333:role/example" }
  }
  mock_resource "aws_eks_cluster" {
    defaults = {
      endpoint              = "https://api.example.org"
      certificate_authority = [{ data = "Zml4dHVyZS1jYQ==" }]
    }
  }
  mock_resource "aws_launch_template" {
    defaults = { id = "lt-0123456789abcdef0", latest_version = 3 }
  }
}

variables {
  name               = "example-eks"
  kubernetes_version = "1.34"
  subnet_ids         = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
  create_iam_roles   = true
  node_groups = {
    general = {
      subnet_ids              = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
      instance_types          = ["m7i.large"]
      min_size                = 1
      desired_size            = 1
      max_size                = 3
      managed_launch_template = {}
    }
  }
}

run "managed_defaults" {
  command = apply
  assert {
    condition = (
      length(aws_iam_role.compute) == 2 &&
      length(aws_iam_role_policy_attachment.compute) == 4 &&
      aws_iam_role_policy_attachment.compute["managed/AmazonEKS_CNI_Policy"].policy_arn == "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy" &&
      aws_launch_template.node["general"].image_id == null &&
      aws_launch_template.node["general"].user_data == null &&
      aws_launch_template.node["general"].metadata_options[0].http_tokens == "required" &&
      one(aws_launch_template.node["general"].block_device_mappings).ebs[0].encrypted &&
      aws_eks_node_group.this["general"].launch_template[0].version == "3"
    )
    error_message = "Managed nodes must use the EKS image, encrypted storage, IMDSv2 and the generated template version."
  }
}

run "auto_only_roles" {
  command = apply
  variables {
    auto_mode   = {}
    node_groups = {}
  }
  assert {
    condition = (
      length(aws_iam_role.compute) == 2 &&
      length(aws_iam_role_policy_attachment.compute) == 7 &&
      contains(keys(aws_iam_role.compute), "auto") &&
      length(aws_launch_template.node) == 0 &&
      length(aws_eks_node_group.this) == 0
    )
    error_message = "Auto Mode alone only needs its cluster and minimal node roles."
  }
}

run "mixed_roles" {
  command = apply
  variables {
    auto_mode = {}
    controller_identities = {
      load_balancer = {
        namespace       = "kube-system"
        service_account = "aws-load-balancer-controller"
        policy_arn      = "arn:aws:iam::111122223333:policy/example-load-balancer"
      }
    }
  }
  assert {
    condition = (
      length(aws_iam_role.compute) == 3 &&
      length(aws_iam_role_policy_attachment.compute) == 10 &&
      contains(jsondecode(aws_iam_role.compute["cluster"].assume_role_policy).Statement[0].Action, "sts:TagSession") &&
      aws_iam_role_policy_attachment.compute["auto/AmazonEKSWorkerNodeMinimalPolicy"].policy_arn == "arn:aws:iam::aws:policy/AmazonEKSWorkerNodeMinimalPolicy" &&
      aws_iam_role_policy_attachment.controller["load_balancer"].policy_arn == "arn:aws:iam::111122223333:policy/example-load-balancer" &&
      jsondecode(aws_iam_role.controller["load_balancer"].assume_role_policy).Statement[0].Condition.StringEquals["aws:RequestTag/kubernetes-service-account"] == "aws-load-balancer-controller"
    )
    error_message = "Mixed compute needs distinct node roles and a controller role scoped to its service account."
  }
}

run "managed_image_with_script" {
  command = apply
  variables {
    node_groups = {
      general = {
        subnet_ids     = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
        instance_types = ["m7i.large"]
        min_size       = 1
        desired_size   = 1
        max_size       = 3
        managed_launch_template = {
          bootstrap_script = "#!/bin/bash\nset -eu\ntrue"
        }
      }
    }
  }
  assert {
    condition = (
      aws_launch_template.node["general"].image_id == null &&
      strcontains(base64decode(aws_launch_template.node["general"].user_data), "Content-Type: text/x-shellscript") &&
      !strcontains(base64decode(aws_launch_template.node["general"].user_data), "application/node.eks.aws")
    )
    error_message = "EKS must remain responsible for node configuration when it selects the image."
  }
}

run "custom_image_and_script" {
  command = apply
  variables {
    cluster_role_arn = "arn:aws:iam::111122223333:role/example-cluster"
    node_groups = {
      general = {
        node_role_arn  = "arn:aws:iam::111122223333:role/example-nodes"
        subnet_ids     = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
        instance_types = ["m7i.large"]
        min_size       = 1
        desired_size   = 1
        max_size       = 3
        managed_launch_template = {
          ami_id           = "ami-0123456789abcdef0"
          bootstrap_script = "#!/bin/bash\nset -eu\ntrue"
          volume_size_gib  = 64
        }
      }
    }
  }
  assert {
    condition = (
      length(aws_iam_role.compute) == 0 &&
      aws_launch_template.node["general"].image_id == "ami-0123456789abcdef0" &&
      strcontains(base64decode(aws_launch_template.node["general"].user_data), "application/node.eks.aws") &&
      strcontains(base64decode(aws_launch_template.node["general"].user_data), "https://api.example.org") &&
      strcontains(base64decode(aws_launch_template.node["general"].user_data), "Zml4dHVyZS1jYQ==") &&
      strcontains(base64decode(aws_launch_template.node["general"].user_data), "#!/bin/bash\nset -eu\ntrue")
    )
    error_message = "A custom AL2023 image needs nodeadm configuration alongside the caller's script, and supplied roles must win."
  }
}

run "reject_missing_roles" {
  command = plan
  variables {
    create_iam_roles = false
  }
  expect_failures = [aws_eks_cluster.this]
}
