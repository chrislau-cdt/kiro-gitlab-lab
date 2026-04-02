################################################################################
# EKS Cluster (Auto Mode with Fargate)
################################################################################

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = "${var.project_name}-eks"
  kubernetes_version = var.eks_cluster_version

  vpc_id     = aws_vpc.main.id
  subnet_ids = aws_subnet.private[*].id

  # EKS Auto Mode — requires compute, load balancing, and block storage all enabled
  compute_config = {
    enabled    = true
    node_pools = ["general-purpose"]
  }

  # Private cluster endpoint, public access restricted
  endpoint_private_access = true
  endpoint_public_access  = true
  endpoint_public_access_cidrs = ["0.0.0.0/0"]

  # Fargate profiles
  fargate_profiles = {
    default = {
      name = "default"
      selectors = [
        {
          namespace = "default"
        },
        {
          namespace = "hotel-app"
        }
      ]
      subnet_ids = aws_subnet.private[*].id
    }
    kube_system = {
      name = "kube-system"
      selectors = [
        {
          namespace = "kube-system"
        }
      ]
      subnet_ids = aws_subnet.private[*].id
    }
  }

  # Cluster access
  enable_cluster_creator_admin_permissions = true

  # Encryption
  encryption_config = {
    resources = ["secrets"]
  }

  # Logging
  enabled_log_types = ["api", "audit", "authenticator", "controllerManager", "scheduler"]

  tags = {
    Name = "${var.project_name}-eks"
  }
}

################################################################################
# AWS Load Balancer Controller (for ALB Ingress)
################################################################################

module "aws_load_balancer_controller_irsa" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.0"

  name = "${var.project_name}-aws-lbc-irsa"

  attach_load_balancer_controller_policy = true

  oidc_providers = {
    main = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:aws-load-balancer-controller"]
    }
  }
}
