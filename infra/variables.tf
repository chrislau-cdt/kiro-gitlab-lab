variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "ap-southeast-1"
}

variable "project_name" {
  description = "Project name used for resource naming and tagging"
  type        = string
  default     = "gitlab-kiro"
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, production)"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.1.0.0/16"
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["ap-southeast-1a", "ap-southeast-1b"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.1.1.0/24", "10.1.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets"
  type        = list(string)
  default     = ["10.1.3.0/24", "10.1.4.0/24"]
}

variable "gitlab_instance_type" {
  description = "EC2 instance type for GitLab self-hosted"
  type        = string
  default     = "t3.large"
}

variable "gitlab_ami_id" {
  description = "AMI ID for GitLab EC2 instance (Amazon Linux 2023)"
  type        = string
  default     = ""
}

variable "gitlab_key_pair_name" {
  description = "Name of the SSH key pair for GitLab EC2 instance"
  type        = string
  default     = "gitlab-key"
}

variable "gitlab_volume_size" {
  description = "Root volume size in GB for GitLab EC2 instance"
  type        = number
  default     = 50
}

variable "eks_cluster_version" {
  description = "Kubernetes version for EKS cluster"
  type        = string
  default     = "1.35"
}

variable "gitlab_url" {
  description = "GitLab instance URL for OIDC provider configuration"
  type        = string
  default     = "https://gitlab.example.com"
}
