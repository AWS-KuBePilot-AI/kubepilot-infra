variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "vpc_cidr" {
  type = string
}

variable "availability_zones" {
  type = list(string)
}

variable "public_subnet_cidrs" {
  type = list(string)
}

variable "private_app_subnet_cidrs" {
  type = list(string)
}

variable "private_db_subnet_cidrs" {
  type = list(string)
}

variable "eks_cluster_name" {
  description = "EKS cluster name. Subnets are tagged so the Load Balancer Controller can auto-discover them."
  type        = string
}

variable "enable_vpc_endpoints" {
  description = "Create interface VPC endpoints for ECR, CloudWatch, Bedrock, Secrets Manager."
  type        = bool
  default     = true
}

variable "cloudwatch_kms_key_arn" {
  description = "KMS key ARN for encrypting VPC Flow Logs CloudWatch log group."
  type        = string
  default     = ""
}
