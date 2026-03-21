###############################################################
# variables.tf
###############################################################

variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "ap-south-1" # Mumbai — closest to Ahmedabad
}

variable "project" {
  description = "Project name prefix for all resources"
  type        = string
  default     = "docker-stack"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner tag for billing tracking"
  type        = string
  default     = "aditya"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR for public subnet-1"
  type        = string
  default     = "10.0.1.0/24"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.micro" # Free-tier eligible
}

#variable "public_key_material" {
#  description = "SSH public key content (~/.ssh/id_rsa.pub)"
#  type        = string
#  sensitive   = true
#}

variable "allowed_ssh_cidr" {
  description = "Your IP for SSH access (use x.x.x.x/32 for single IP)"
  type        = string
  default     = "0.0.0.0/0" # Restrict this in production!
}

variable "allowed_monitoring_cidr" {
  description = "CIDR allowed to access Prometheus (9090) and Grafana (3000)"
  type        = string
  default     = "0.0.0.0/0" # Restrict to your IP in production
}
