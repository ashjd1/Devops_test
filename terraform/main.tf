# terraform {
#   required_version = ">= 1.5.0"

#   required_providers {
#     aws = {
#       source  = "hashicorp/aws"
#       version = "~> 5.0"
#     }
#   }
# }

# provider "aws" {
#   region = "us-east-1"
# }

# data "aws_vpc" "default" {
#   default = true
# }

# data "aws_ami" "al2023" {
#   most_recent = true
#   owners      = ["amazon"]

#   filter {
#     name   = "name"
#     values = ["al2023-ami-*-x86_64"]
#   }
# }

# resource "aws_security_group" "app" {
#   name        = "orders-service-sg"
#   description = "Orders service"
#   vpc_id      = data.aws_vpc.default.id

#   ingress {
#     description = "SSH"
#     from_port   = 22
#     to_port     = 22
#     protocol    = "tcp"
#     cidr_blocks = ["0.0.0.0/0"]
#   }

#   egress {
#     from_port   = 0
#     to_port     = 0
#     protocol    = "-1"
#     cidr_blocks = ["0.0.0.0/0"]
#   }
# }

# resource "aws_instance" "app" {
#   ami                    = data.aws_ami.al2023.id
#   instance_type          = "t3.micro"
#   vpc_security_group_ids = [aws_security_group.app.id]
#   iam_instance_profile   = aws_iam_instance_profile.app.name

#   user_data = <<-EOF
#     #!/bin/bash
#     echo "TODO: install Docker, log in to ECR, pull and run the image"
#   EOF

#   tags = {
#     Name = "orders-service"
#   }
# }

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      Project   = var.ecr_repo_name
      ManagedBy = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_vpc" "default" {
  default = true
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

locals {
  ecr_registry = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
  image_uri    = "${local.ecr_registry}/${var.ecr_repo_name}:${var.image_tag}"
}

# --- Observability: CloudWatch Logs + Alarm + SNS ---

resource "aws_cloudwatch_log_group" "app" {
  name              = "/ec2/${var.ecr_repo_name}"
  retention_in_days = 7
}

resource "aws_sns_topic" "alerts" {
  name = "${var.ecr_repo_name}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_metric_alarm" "status_check" {
  alarm_name          = "${var.ecr_repo_name}-status-check-failed"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "StatusCheckFailed"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  treat_missing_data  = "notBreaching"
  alarm_description   = "Triggers if EC2 instance fails status checks"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    InstanceId = aws_instance.app.id
  }
}

# --- Networking: App port only; SSM replaces SSH ---

resource "aws_security_group" "app_sg" {
  name        = "${var.ecr_repo_name}-sg"
  description = "Allow public HTTP to app port only; access via SSM"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "App HTTP port"
    from_port   = var.app_port
    to_port     = var.app_port
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# --- Compute: Single Free-Tier EC2 Instance with IMDSv2 ---

resource "aws_instance" "app" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  vpc_security_group_ids      = [aws_security_group.app_sg.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_profile.name
  associate_public_ip_address = true
  user_data_replace_on_change = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  depends_on = [
    aws_cloudwatch_log_group.app,
    aws_iam_role_policy.ecr_and_logs
  ]

  user_data = <<-EOF
    #!/bin/bash
    set -euxo pipefail
    dnf update -y
    dnf install -y docker
    systemctl enable --now docker

    aws ecr get-login-password --region ${var.aws_region} \
      | docker login --username AWS --password-stdin ${local.ecr_registry}

    docker pull ${local.image_uri}
    docker run -d --name app --restart unless-stopped \
      -p ${var.app_port}:${var.app_port} \
      --log-driver=awslogs \
      --log-opt awslogs-region=${var.aws_region} \
      --log-opt awslogs-group=${aws_cloudwatch_log_group.app.name} \
      --log-opt awslogs-stream=app-container \
      ${local.image_uri}
  EOF

  tags = {
    Name = var.ecr_repo_name
  }
}