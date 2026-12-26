locals {
  node_templates = {
    for key, group in var.node_groups : key => group.managed_launch_template
    if group.managed_launch_template != null
  }
  # EKS merges its own node configuration only when it selects the AMI.
  node_config = {
    for key, template in local.node_templates : key => yamlencode({
      apiVersion = "node.eks.aws/v1alpha1"
      kind       = "NodeConfig"
      spec = {
        cluster = {
          name                 = aws_eks_cluster.this.name
          apiServerEndpoint    = aws_eks_cluster.this.endpoint
          certificateAuthority = aws_eks_cluster.this.certificate_authority[0].data
          cidr                 = aws_eks_cluster.this.kubernetes_network_config[0].service_ipv4_cidr
        }
      }
    }) if template.ami_id != null
  }
}

resource "aws_launch_template" "node" {
  for_each    = local.node_templates
  name_prefix = "${substr(var.name, 0, 40)}-${substr(each.key, 0, 32)}-"
  image_id    = each.value.ami_id
  tags        = var.tags

  user_data = each.value.ami_id == null && each.value.bootstrap_script == null ? null : base64encode(templatefile(
    "${path.module}/node-user-data.tftpl", {
      script      = each.value.bootstrap_script
      node_config = lookup(local.node_config, each.key, null)
    }
  ))

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = each.value.root_device_name
    ebs {
      delete_on_termination = true
      encrypted             = true
      kms_key_id            = each.value.kms_key_arn
      volume_size           = each.value.volume_size_gib
      volume_type           = "gp3"
    }
  }

  lifecycle {
    precondition {
      condition     = each.value.bootstrap_script == null || length(base64encode(each.value.bootstrap_script)) <= 18432
      error_message = "Keep bootstrap scripts below 13.5 KiB to leave space for the MIME envelope and node configuration."
    }
  }
}
