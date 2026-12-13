output "alb_production_url" {
  description = "Production URL for the Spring Boot service"
  value       = "http://${aws_lb.main.dns_name}"
}

output "alb_test_url" {
  description = "Blue/Green staging verification URL (port 8080)"
  value       = "http://${aws_lb.main.dns_name}:8080"
}

output "ecr_repository_url" {
  description = "ECR Repository URI"
  value       = aws_ecr_repository.app.repository_url
}

output "github_oidc_role_arn" {
  description = "IAM Role ARN for GitHub Actions OIDC authentication"
  value       = aws_iam_role.github_oidc_role.arn
}

output "codestar_connection_arn" {
  description = "ARN of the GitHub CodeStar connection to authorize in the AWS Console"
  value       = aws_codestarconnections_connection.github.arn
}