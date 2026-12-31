output "server_instance_id" {
  description = "EC2 instance ID of the production server."
  value       = aws_instance.server.id
}

output "server_public_ip" {
  description = "Public IP address of the production server."
  value       = aws_instance.server.public_ip
}

output "deployments_bucket_name" {
  description = "S3 bucket used for deployment artifacts."
  value       = aws_s3_bucket.deployments.id
}

output "github_oidc_provider_arn" {
  description = "GitHub Actions OIDC provider ARN."
  value       = aws_iam_openid_connect_provider.github.arn
}

output "github_deployment_role_arn" {
  description = "IAM role assumed by GitHub Actions to deploy through SSM."
  value       = aws_iam_role.github_actions_website_deployment.arn
}
