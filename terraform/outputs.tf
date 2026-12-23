output "app_url" {
  description = "Public health endpoint URL"
  value       = "http://${aws_instance.app.public_ip}:${var.app_port}/health"
}

output "orders_url" {
  description = "Public orders endpoint URL"
  value       = "http://${aws_instance.app.public_ip}:${var.app_port}/orders"
}

output "instance_id" {
  description = "EC2 Instance ID for SSM Session Manager"
  value       = aws_instance.app.id
}