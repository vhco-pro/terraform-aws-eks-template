terraform {
  required_version = ">= 1.7"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }
}

variable "port" {
  type = number
  validation {
    condition     = var.port > 0 && var.port < 65536 && floor(var.port) == var.port
    error_message = "Use an allocated local TCP port."
  }
}

variable "owner" {
  type = string
}

provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
  endpoints {
    ec2 = "http://127.0.0.1:${var.port}"
    eks = "http://127.0.0.1:${var.port}"
    iam = "http://127.0.0.1:${var.port}"
  }
}

# The disposable Floci fixture has no network traffic or log destination.
# Review the exception before 2027-03-31.
#trivy:ignore:AWS-0178:exp:2027-03-31
resource "aws_vpc" "fixture" {
  cidr_block           = "10.1.0.0/16"
  enable_dns_hostnames = true
}

resource "aws_subnet" "fixture" {
  for_each          = { a = 0, b = 1 }
  vpc_id            = aws_vpc.fixture.id
  cidr_block        = cidrsubnet(aws_vpc.fixture.cidr_block, 8, each.value)
  availability_zone = "us-east-1${each.key}"
}

resource "aws_iam_role" "fixture" {
  for_each = { cluster = "eks.amazonaws.com", nodes = "ec2.amazonaws.com" }
  name     = "catalog-${each.key}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = each.value }
    }]
  })
}

data "aws_eks_addon_version" "coredns" {
  addon_name         = "coredns"
  kubernetes_version = "1.34"
}

module "cluster" {
  source             = "../.."
  name               = "catalog-eks"
  kubernetes_version = "1.34"
  cluster_role_arn   = aws_iam_role.fixture["cluster"].arn
  subnet_ids         = [for subnet in aws_subnet.fixture : subnet.id]
  platform_addons = {
    coredns = { version = data.aws_eks_addon_version.coredns.version, adopt_existing = true }
  }
  node_groups = {
    general = {
      node_role_arn  = aws_iam_role.fixture["nodes"].arn
      subnet_ids     = [for subnet in aws_subnet.fixture : subnet.id]
      instance_types = ["m7i.large"]
      min_size       = 1
      desired_size   = 1
      max_size       = 3
    }
  }
  tags = { owner = var.owner }
}
