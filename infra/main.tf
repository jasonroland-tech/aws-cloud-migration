# The AWS side of the landing spot for migrated servers. MGN itself is initialized in the console
# (one click); this code makes what the migrated server launches into.
terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  #   terraform init -backend-config="bucket=lakeview-tfstate-<dev account id>"
  backend "s3" {
    key          = "migration/dev.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-2"
  default_tags {
    tags = { Project = "lakeview-migration", Environment = "dev", Owner = "infrastructure-team", ManagedBy = "terraform" }
  }
}

variable "my_ip" {
  description = "Your public IP, for testing the migrated site (curl https://checkip.amazonaws.com)."
  type        = string
}

data "aws_vpc" "default" {
  default = true
}

# Migrated portal: HTTP from you only. No SSH; it's managed with Systems Manager after cutover.
resource "aws_security_group" "migrated" {
  name        = "lakeview-migrated-portal"
  description = "HTTP from the tester only"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_vpc_security_group_ingress_rule" "http_from_me" {
  security_group_id = aws_security_group.migrated.id
  cidr_ipv4         = "${var.my_ip}/32"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.migrated.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# After cutover the server is run like the rest of the fleet: Systems Manager, no SSH.
resource "aws_iam_role" "migrated" {
  name = "lakeview-migrated-server"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.migrated.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "migrated" {
  name = "lakeview-migrated-server"
  role = aws_iam_role.migrated.name
}

output "security_group_id" {
  value = aws_security_group.migrated.id
}

output "instance_profile" {
  value = aws_iam_instance_profile.migrated.name
}
