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

variable "db_name" {
  description = "Initial database name for Aurora PostgreSQL"
  type        = string
  default     = "appdb"
}

variable "db_master_username" {
  description = "Aurora master username; its generated password is managed in Secrets Manager"
  type        = string
  default     = "appadmin"
}

variable "db_min_capacity" {
  description = "Minimum Aurora Serverless v2 capacity in ACUs"
  type        = number
  default     = 0.5
}

variable "db_max_capacity" {
  description = "Maximum Aurora Serverless v2 capacity in ACUs"
  type        = number
  default     = 4
}

variable "db_instance_count" {
  description = "Number of Aurora Serverless v2 instances"
  type        = number
  default     = 2
}