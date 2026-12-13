variable "aws_region" {
  description = "AWS region to deploy the infrastructure"
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "Project prefix for all AWS resources"
  type        = string
  default     = "spring-data-jpa-postgres"
}

variable "github_repo" {
  description = "GitHub repository in 'owner/repo' format"
  type        = string
}

variable "deployment_strategy" {
  description = "ECS deployment strategy: 'BLUE_GREEN' or 'ROLLING'"
  type        = string
  default     = "BLUE_GREEN"

  validation {
    condition     = contains(["BLUE_GREEN", "ROLLING"], var.deployment_strategy)
    error_message = "deployment_strategy must be either 'BLUE_GREEN' or 'ROLLING'."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}