# ─────────────────────────────────────────────────────────────────────────────
# variables.tf — All input variables for KubePilot AI infrastructure.
# Values are supplied by environments/dev.tfvars or environments/prod.tfvars.
# ─────────────────────────────────────────────────────────────────────────────

# ── Core ──────────────────────────────────────────────────────────────────────

variable "project" {
  description = "Project identifier used in all resource names and tags."
  type        = string
  default     = "kubepilot"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project))
    error_message = "Project must be lowercase alphanumeric with hyphens."
  }
}

variable "environment" {
  description = "Deployment environment. Controls resource sizing, retention, and feature flags."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "Environment must be 'dev' or 'prod'."
  }
}

variable "aws_region" {
  description = "AWS region. Must be us-east-1 — WAF for CloudFront requires CLOUDFRONT scope which is us-east-1 only."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = var.aws_region == "us-east-1"
    error_message = "KubePilot must deploy in us-east-1 (WAF+CloudFront CLOUDFRONT scope constraint)."
  }
}

variable "team" {
  description = "Team responsible for this infrastructure. Applied as a tag."
  type        = string
  default     = "platform"
}

# ── Networking ────────────────────────────────────────────────────────────────

variable "vpc_cidr" {
  description = "Primary CIDR block for the KubePilot VPC."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "VPC CIDR must be a valid IPv4 CIDR block."
  }
}

variable "availability_zones" {
  description = "Two AZs for subnet placement. Must be in the same region as aws_region."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]

  validation {
    condition     = length(var.availability_zones) == 2
    error_message = "Exactly two availability zones are required."
  }
}

variable "public_subnet_cidrs" {
  description = "CIDRs for public subnets (one per AZ). Host the NAT Gateway and Application Load Balancer."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]

  validation {
    condition     = length(var.public_subnet_cidrs) == 2
    error_message = "Exactly 2 public subnet CIDRs required."
  }
}

variable "private_app_subnet_cidrs" {
  description = "CIDRs for private application subnets (one per AZ). Host EKS worker nodes."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]

  validation {
    condition     = length(var.private_app_subnet_cidrs) == 2
    error_message = "Exactly 2 private-app subnet CIDRs required."
  }
}

variable "private_db_subnet_cidrs" {
  description = "CIDRs for private DB subnets (one per AZ). Reserved for Phase 8 ElastiCache."
  type        = list(string)
  default     = ["10.0.21.0/24", "10.0.22.0/24"]

  validation {
    condition     = length(var.private_db_subnet_cidrs) == 2
    error_message = "Exactly 2 private-db subnet CIDRs required."
  }
}

variable "enable_vpc_endpoints" {
  description = "Create interface VPC endpoints for ECR, CloudWatch, Bedrock, Secrets Manager to eliminate NAT costs from private subnets."
  type        = bool
  default     = true
}

# ── EKS ───────────────────────────────────────────────────────────────────────

variable "eks_cluster_version" {
  description = "Kubernetes version for the EKS cluster."
  type        = string
  default     = "1.30"

  validation {
    condition     = can(regex("^1\\.(2[5-9]|3[0-9])$", var.eks_cluster_version))
    error_message = "EKS version must be between 1.25 and 1.39."
  }
}

variable "eks_node_instance_types" {
  description = "EC2 instance types for the managed node group. t3.medium = 2 vCPU / 4 GB RAM."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "eks_node_desired_size" {
  description = "Desired number of EKS worker nodes."
  type        = number
  default     = 2

  validation {
    condition     = var.eks_node_desired_size >= 1 && var.eks_node_desired_size <= 10
    error_message = "Desired node count must be between 1 and 10."
  }
}

variable "eks_node_min_size" {
  description = "Minimum number of worker nodes (autoscaler lower bound)."
  type        = number
  default     = 2
}

variable "eks_node_max_size" {
  description = "Maximum number of worker nodes (autoscaler upper bound)."
  type        = number
  default     = 4
}

variable "eks_node_disk_size_gb" {
  description = "EBS root volume size in GB for each EKS worker node."
  type        = number
  default     = 20
}

variable "eks_public_access_cidrs" {
  description = "CIDRs allowed to reach the EKS public API endpoint. Restrict to office/VPN IPs in production."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "eks_enable_public_endpoint" {
  description = "Expose the EKS API server via a public endpoint. Required for kubectl from developer workstations."
  type        = bool
  default     = true
}

# ── ECR ───────────────────────────────────────────────────────────────────────

variable "ecr_repositories" {
  description = "ECR repository names for all four KubePilot services."
  type        = list(string)
  default = [
    "infragui/kubepilot-ui",
    "infragui/kubepilot-api",
    "infragui/kubepilot-agent",
    "infragui/kubepilot-observability-agent",
  ]
}

variable "ecr_image_tag_mutability" {
  description = "ECR tag mutability. MUTABLE allows overwriting tags (required for :latest in CI)."
  type        = string
  default     = "MUTABLE"

  validation {
    condition     = contains(["MUTABLE", "IMMUTABLE"], var.ecr_image_tag_mutability)
    error_message = "ECR tag mutability must be MUTABLE or IMMUTABLE."
  }
}

variable "ecr_lifecycle_tagged_count" {
  description = "Number of tagged images to retain per ECR repository before pruning older ones."
  type        = number
  default     = 10
}

# ── KMS ───────────────────────────────────────────────────────────────────────

variable "kms_deletion_window_in_days" {
  description = "KMS key deletion waiting period (7–30 days). Deletion is irreversible — choose 30 for production."
  type        = number
  default     = 30

  validation {
    condition     = var.kms_deletion_window_in_days >= 7 && var.kms_deletion_window_in_days <= 30
    error_message = "KMS deletion window must be 7–30 days."
  }
}

# ── DNS / TLS ─────────────────────────────────────────────────────────────────

variable "domain_name" {
  description = "Base domain name for KubePilot (e.g. yourdomain.com). Leave empty to skip Route53/ACM/CloudFront."
  type        = string
  default     = ""
}

variable "subdomain" {
  description = "Subdomain prefix for the KubePilot UI (e.g. kubepilot → kubepilot.yourdomain.com)."
  type        = string
  default     = "kubepilot"
}

variable "create_hosted_zone" {
  description = "Create a new Route53 hosted zone for domain_name. Set false if the zone already exists in this account."
  type        = bool
  default     = false
}

# ── CloudFront / ALB ──────────────────────────────────────────────────────────

variable "alb_dns_name" {
  description = <<-EOT
    DNS name of the ALB that the AWS Load Balancer Controller provisions after EKS is deployed.
    Leave empty on the first apply. After Phase 3 (EKS+Helm), re-apply with this value to wire up CloudFront.
  EOT
  type        = string
  default     = ""
}

variable "enable_cloudfront" {
  description = "Create the CloudFront distribution. Requires alb_dns_name to be set (Phase 3+)."
  type        = bool
  default     = false
}

variable "cloudfront_price_class" {
  description = "CloudFront price class. PriceClass_100 = US + EU edge locations (cost-optimised)."
  type        = string
  default     = "PriceClass_100"

  validation {
    condition     = contains(["PriceClass_All", "PriceClass_200", "PriceClass_100"], var.cloudfront_price_class)
    error_message = "Invalid CloudFront price class."
  }
}

# ── SNS ───────────────────────────────────────────────────────────────────────

variable "alarm_email" {
  description = "Email address to receive CloudWatch alarm notifications and KubePilot incident alerts."
  type        = string
  default     = ""
}

# ── Secrets Manager ───────────────────────────────────────────────────────────

variable "bedrock_model_id" {
  description = "AWS Bedrock model ID for RCA generation. Stored in Secrets Manager and read by the agent via IRSA."
  type        = string
  default     = "anthropic.claude-3-5-sonnet-20241022-v2:0"
}

# ── GitHub OIDC ───────────────────────────────────────────────────────────────

variable "github_org" {
  description = "GitHub organisation name. Used to scope the OIDC trust policy for GitHub Actions."
  type        = string
  default     = "AWS-KuBePilot-AI"
}

variable "github_repositories" {
  description = "GitHub repository names (within github_org) that may assume the ECR push role via OIDC."
  type        = list(string)
  default     = ["kubepilot-ui", "kubepilot-api", "kubepilot-agent", "kubepilot-infra"]
}

# ── CloudTrail ────────────────────────────────────────────────────────────────

variable "enable_cloudtrail" {
  description = "Enable CloudTrail for full API call auditing. Required for production compliance."
  type        = bool
  default     = true
}

# ── Observability ─────────────────────────────────────────────────────────────

variable "log_retention_days" {
  description = "CloudWatch log group retention in days."
  type        = number
  default     = 30
}
