variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "ap-south-1"
}

variable "instance_type" {
  description = "EC2 instance type (Free Tier eligible)"
  type        = string
  default     = "t3.micro"
}

variable "image_tag" {
  description = "Docker image tag (Git commit SHA) in ECR"
  type        = string
}

variable "ecr_repo_name" {
  description = "Existing Amazon ECR repository name"
  type        = string
  default     = "devops-test-app"
}

variable "app_port" {
  description = "Container HTTP port"
  type        = number
  default     = 5000
}

variable "alert_email" {
  description = "Email address for CloudWatch Alarm SNS notifications"
  type        = string
}