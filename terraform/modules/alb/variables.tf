variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "vpc_id" {
  description = "VPC ID where the ALB security group is created."
  type        = string
}

variable "account_id" {
  type = string
}

variable "oidc_provider_url" {
  description = "EKS OIDC issuer URL (without https://) for the ALB controller IRSA trust policy."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the EKS OIDC provider."
  type        = string
}

variable "k8s_namespace" {
  description = "Kubernetes namespace where the ALB controller runs."
  type        = string
  default     = "kube-system"
}

variable "service_account_name" {
  description = "Kubernetes ServiceAccount name for the ALB controller."
  type        = string
  default     = "aws-load-balancer-controller"
}
