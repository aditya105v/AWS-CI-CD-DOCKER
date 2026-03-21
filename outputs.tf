###############################################################
# outputs.tf
###############################################################

output "instance_id" {
  description = "EC2 Instance ID"
  value       = aws_instance.main.id
}

output "public_ip" {
  description = "Elastic (static) public IP of the instance"
  value       = aws_eip.main.public_ip
}

output "private_ip" {
  description = "Private IP within the VPC"
  value       = aws_instance.main.private_ip
}

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "Public Subnet 1 ID"
  value       = aws_subnet.public_1.id
}

output "ssh_command" {
  description = "SSH into the instance"
  value       = "ssh -i ~/.ssh/id_rsa ec2-user@${aws_eip.main.public_ip}"
}

output "nginx_url" {
  description = "Nginx web server URL"
  value       = "http://${aws_eip.main.public_ip}"
}

output "prometheus_url" {
  description = "Prometheus dashboard URL"
  value       = "http://${aws_eip.main.public_ip}:9090"
}

output "grafana_url" {
  description = "Grafana dashboard URL (admin / admin on first login)"
  value       = "http://${aws_eip.main.public_ip}:3000"
}
