variable "name_prefix" {
  type = string
}

variable "cluster_name" {
  description = "Full EKS cluster name (used as the AWS resource name)."
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version."
  type        = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  description = "Worker nodes run in these private subnets."
  type        = list(string)
}

variable "kms_key_arn" {
  description = "KMS key for EKS secrets envelope encryption."
  type        = string
}

variable "node_instance_types" {
  type    = list(string)
  default = ["t3.medium"]
}

variable "node_desired_size" {
  type    = number
  default = 2
}

variable "node_min_size" {
  type    = number
  default = 2
}

variable "node_max_size" {
  type    = number
  default = 4
}

variable "node_disk_size_gb" {
  type    = number
  default = 20
}

variable "public_access_cidrs" {
  description = "CIDRs that may access the EKS public API endpoint."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "enable_public_endpoint" {
  type    = bool
  default = true
}

variable "cloudwatch_log_group_name" {
  description = "Pre-created CloudWatch log group for EKS control plane logs."
  type        = string
  default     = ""
}

variable "additional_node_sg_ids" {
  description = "Additional security group IDs to attach to EKS worker nodes."
  type        = list(string)
  default     = []
}
