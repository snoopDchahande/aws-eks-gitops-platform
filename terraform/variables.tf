variable "aws_region" {
  description = "ASW region for infrastructure"
  type        = string
}

variable "project_name" {
  description = "Project_name"
  type        = string
  default     = "aws-eks-gitops-platform"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"

}

variable "availability_zones" {
  description = "Availability zones for subnets"
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets"
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "aws_profile" {
  description = "AWS CLI profile for authentication"
  type        = string
}

variable "aws_account_id" {
  description = "Allowed AWS account ID"
  type        = string
}
