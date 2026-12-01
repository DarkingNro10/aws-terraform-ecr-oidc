terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-2"
}

variable "github_org" {
  default = "DarkingNro10"
}

variable "github_repo" {
  default = "aws-terraform-ecr-oidc"
}

# 1. Repositorio ECR Inmutable (ya creado)
resource "aws_ecr_repository" "mi_repo_inmutable" {
  name                 = "lab-ecr-inmutable"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name        = "lab-ecr-inmutable"
    Environment = "Tecsup-Lab"
  }
}

# 2. IAM Identity Provider OIDC para GitHub Actions
resource "aws_iam_openid_connect_provider" "github_oidc" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1", "1c58a3a8518e8759bf075b76b750d4f2df264fcd"]
}

# 3. IAM Role de tipo Web Identity restringido únicamente a tu repositorio
resource "aws_iam_role" "github_actions_ecr_role" {
  name = "GitHubActions-ECR-OIDC-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github_oidc.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = "repo:${var.github_org}/${var.github_repo}:*"
          }
        }
      }
    ]
  })
}

# 4. Permisos necesarios para publicar imágenes en Amazon ECR
resource "aws_iam_role_policy_attachment" "ecr_power_user" {
  role       = aws_iam_role.github_actions_ecr_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
}

output "ecr_repository_url" {
  value = aws_ecr_repository.mi_repo_inmutable.repository_url
}

output "iam_role_arn" {
  value = aws_iam_role.github_actions_ecr_role.arn
}
