terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  required_version = ">= 1.2"
}

provider "aws" {
  region = "ca-central-1"
}

# ============================================================
# IAM ROLES
# ============================================================

resource "aws_iam_role" "instance_role" {
  name = "instanceRole"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "ec2.amazonaws.com"
      }

      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role" "github_actions_website_deployment" {
  name        = "GitHubActionsWebsiteDeployment"
  description = "Allows GitHub Actions to deploy website artifacts to AWS using OIDC."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Federated = "arn:aws:iam::149828426198:oidc-provider/token.actions.githubusercontent.com"
      }

      Action = "sts:AssumeRoleWithWebIdentity"

      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:Vitor-Curado@83130302/vitorcurado-server@1119279667:ref:refs/heads/main"
        }
      }
    }]
  })
}

resource "aws_iam_role" "website_deployment_artifact_upload" {
  name        = "WebsiteDeploymentArtifactUpload"
  description = "Allows GitHub Actions to upload website deployment artifacts to the designated S3 bucket."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Federated = "arn:aws:iam::149828426198:oidc-provider/token.actions.githubusercontent.com"
      }

      Action = "sts:AssumeRoleWithWebIdentity"

      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:Vitor-Curado@83130302/vitorcurado-server@1119279667:ref:refs/heads/main"
        }
      }
    }]
  })
}


# ============================================================
# INLINE IAM POLICIES
# ============================================================

resource "aws_iam_role_policy" "instance_artifact_read_only" {
  name = "WebsiteDeploymentArtifactReadOnly"
  role = aws_iam_role.instance_role.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "DownloadWebsiteDeploymentArtifacts"
        Effect = "Allow"

        Action = [
          "s3:GetObject"
        ]

        Resource = "arn:aws:s3:::vitor-curado-deployments-149828426198-ca-central-1-an/releases/*"
      },
      {
        Sid    = "ListWebsiteDeploymentArtifacts"
        Effect = "Allow"

        Action = [
          "s3:ListBucket"
        ]

        Resource = "arn:aws:s3:::vitor-curado-deployments-149828426198-ca-central-1-an"

        Condition = {
          StringLike = {
            "s3:prefix" = [
              "releases/*"
            ]
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "github_actions_website_deployment" {
  name = "GitHubActionsWebsiteDeploymentPolicy"
  role = aws_iam_role.github_actions_website_deployment.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "SendDeploymentCommandsToWebsiteInstance"
        Effect = "Allow"

        Action = [
          "ssm:SendCommand"
        ]

        Resource = [
          "arn:aws:ec2:ca-central-1:149828426198:instance/i-0caa7e72ae267dd09",
          "arn:aws:ssm:ca-central-1::document/AWS-RunShellScript"
        ]
      },
      {
        Sid    = "RetrieveCommandExecutionResults"
        Effect = "Allow"

        Action = [
          "ssm:GetCommandInvocation"
        ]

        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy" "website_deployment_artifact_upload" {
  name = "WebsiteDeploymentArtifactUploadPolicy"
  role = aws_iam_role.website_deployment_artifact_upload.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Sid    = "UploadWebsiteDeploymentArtifacts"
      Effect = "Allow"

      Action = [
        "s3:PutObject"
      ]

      Resource = "arn:aws:s3:::vitor-curado-deployments-149828426198-ca-central-1-an/releases/*"
    }]
  })
}


# ============================================================
# AWS-MANAGED IAM POLICY ATTACHMENTS
# ============================================================

resource "aws_iam_role_policy_attachment" "instance_cloudwatch_agent" {
  role       = aws_iam_role.instance_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy_attachment" "instance_ssm_managed_core" {
  role       = aws_iam_role.instance_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# ============================================================
# GitHub OIDC provider
# ============================================================

resource "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"

  client_id_list = [
    "sts.amazonaws.com"
  ]

  thumbprint_list = [
    "ab9d0263244dd0326eb67015705a667e79cfe998"
  ]
}
