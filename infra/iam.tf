################################################################################
# GitLab OIDC Provider (for CI/CD authentication)
################################################################################

resource "aws_iam_openid_connect_provider" "gitlab" {
  url             = var.gitlab_url
  client_id_list  = ["https://gitlab.example.com"]
  thumbprint_list = ["cf23df2207d99a74fbe169e3eba035e633b65d94"]

  tags = {
    Name = "${var.project_name}-gitlab-oidc"
  }
}

################################################################################
# GitLab CI Runner IAM Role (assumed via OIDC)
################################################################################

resource "aws_iam_role" "gitlab_ci" {
  name = "${var.project_name}-gitlab-ci-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.gitlab.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${replace(var.gitlab_url, "https://", "")}:aud" = "https://gitlab.example.com"
          }
        }
      }
    ]
  })
}

# ECR push/pull permissions for CI
resource "aws_iam_role_policy" "gitlab_ci_ecr" {
  name = "${var.project_name}-gitlab-ci-ecr-policy"
  role = aws_iam_role.gitlab_ci.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload"
        ]
        Resource = "*"
      }
    ]
  })
}

# Terraform state access for CI
resource "aws_iam_role_policy" "gitlab_ci_terraform" {
  name = "${var.project_name}-gitlab-ci-terraform-policy"
  role = aws_iam_role.gitlab_ci.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Resource = [
          "arn:aws:s3:::gitlab-kiro-terraform-state",
          "arn:aws:s3:::gitlab-kiro-terraform-state/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:DeleteItem"
        ]
        Resource = "arn:aws:dynamodb:*:*:table/terraform-lock"
      }
    ]
  })
}

################################################################################
# Hotel App IRSA Role (assumed by pods via ServiceAccount annotation)
################################################################################

resource "aws_iam_role" "hotel_app" {
  name = "${var.project_name}-hotel-app-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = module.eks.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${module.eks.oidc_provider}:sub" = "system:serviceaccount:hotel-app:hotel-app"
            "${module.eks.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "hotel_app_dynamodb" {
  name = "${var.project_name}-hotel-app-dynamodb-policy"
  role = aws_iam_role.hotel_app.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:UpdateItem",
          "dynamodb:DeleteItem",
          "dynamodb:Scan",
          "dynamodb:Query"
        ]
        Resource = [
          aws_dynamodb_table.hotels.arn,
          aws_dynamodb_table.reservations.arn,
          "${aws_dynamodb_table.reservations.arn}/index/*"
        ]
      }
    ]
  })
}

output "hotel_app_role_arn" {
  description = "ARN of the hotel app IRSA role — set as APP_ROLE_ARN in GitLab CI/CD variables"
  value       = aws_iam_role.hotel_app.arn
}

# EKS access for deployment
resource "aws_iam_role_policy" "gitlab_ci_eks" {
  name = "${var.project_name}-gitlab-ci-eks-policy"
  role = aws_iam_role.gitlab_ci.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "eks:DescribeCluster",
          "eks:ListClusters"
        ]
        Resource = module.eks.cluster_arn
      }
    ]
  })
}
