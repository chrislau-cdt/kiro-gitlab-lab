################################################################################
# VPC Outputs
################################################################################

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of public subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of private subnets"
  value       = aws_subnet.private[*].id
}

################################################################################
# EC2 GitLab Outputs
################################################################################

output "gitlab_instance_id" {
  description = "ID of the GitLab EC2 instance"
  value       = aws_instance.gitlab.id
}

output "gitlab_public_ip" {
  description = "Public IP of the GitLab EC2 instance"
  value       = aws_instance.gitlab.public_ip
}

################################################################################
# EKS Outputs
################################################################################

output "eks_cluster_name" {
  description = "Name of the EKS cluster"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Endpoint for the EKS cluster API server"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_certificate_authority" {
  description = "Certificate authority data for the EKS cluster"
  value       = module.eks.cluster_certificate_authority_data
  sensitive   = true
}

################################################################################
# ECR Outputs
################################################################################

output "ecr_repository_url" {
  description = "URL of the ECR repository"
  value       = aws_ecr_repository.hotel_app.repository_url
}

################################################################################
# DynamoDB Outputs
################################################################################

output "dynamodb_hotels_table_name" {
  description = "Name of the hotels DynamoDB table"
  value       = aws_dynamodb_table.hotels.name
}

output "dynamodb_reservations_table_name" {
  description = "Name of the reservations DynamoDB table"
  value       = aws_dynamodb_table.reservations.name
}

################################################################################
# IAM Outputs
################################################################################

output "gitlab_ci_role_arn" {
  description = "ARN of the GitLab CI IAM role for OIDC"
  value       = aws_iam_role.gitlab_ci.arn
}
