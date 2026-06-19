# ─────────────────────────────────────────────────────────────────────────────
# main.tf — Root module. Wires all sub-modules in dependency order.
#
# Deployment sequence:
#   1. KMS     — CMKs for all services (no deps)
#   2. SNS     — incident notification topic (needs KMS)
#   3. CloudWatch — log groups + alarms + CloudTrail (needs KMS, SNS)
#   4. VPC     — network layer (no module deps)
#   5. ECR     — container registries (needs KMS)
#   6. EKS     — cluster + nodes (needs VPC, KMS, CloudWatch log group)
#   7. IAM     — GitHub OIDC + Actions role (needs EKS cluster name, ECR ARNs)
#   8. IRSA    — agent pod IRSA role (needs EKS OIDC, SNS, KMS)
#   9. ALB     — controller IAM (needs EKS OIDC, VPC)
#  10. WAF     — CloudFront WebACL (no module deps)
#  11. Route53 — hosted zone (no module deps; CNAME added after CloudFront)
#  12. ACM     — TLS cert + DNS validation (needs Route53 zone ID)
#  13. CloudFront — CDN (needs WAF, ACM; only when enable_cloudfront = true)
#  14. Secrets Manager — inline resources (needs KMS, SNS)
#
# Run bootstrap first:
#   cd modules/backend && terraform init && terraform apply
# Then:
#   terraform init -backend-config=environments/dev-backend.hcl
#   terraform apply -var-file=environments/dev.tfvars
# ─────────────────────────────────────────────────────────────────────────────

# ── 1. KMS Keys ───────────────────────────────────────────────────────────────
module "kms" {
  source = "./modules/kms"

  name_prefix             = local.name_prefix
  tags                    = local.common_tags
  deletion_window_in_days = var.kms_deletion_window_in_days
  account_id              = local.account_id
  region                  = local.region

  kms_keys = {
    eks = {
      description = "KubePilot EKS secret envelope encryption"
    }
    ecr = {
      description = "KubePilot ECR container image encryption"
    }
    secrets-manager = {
      description = "KubePilot Secrets Manager and SNS message encryption"
    }
    cloudwatch = {
      description = "KubePilot CloudWatch log group encryption"
    }
  }
}

# ── 2. SNS ────────────────────────────────────────────────────────────────────
module "sns" {
  source = "./modules/sns"

  name_prefix = local.name_prefix
  tags        = local.common_tags
  kms_key_arn = module.kms.key_arns["secrets-manager"]
  alarm_email = var.alarm_email
}

# ── 3. CloudWatch + CloudTrail ────────────────────────────────────────────────
module "cloudwatch" {
  source = "./modules/cloudwatch"

  name_prefix       = local.name_prefix
  tags              = local.common_tags
  region            = local.region
  account_id        = local.account_id
  kms_key_arn       = module.kms.key_arns["cloudwatch"]
  sns_topic_arn     = module.sns.topic_arn
  eks_cluster_name  = local.eks_cluster_name
  enable_cloudtrail = var.enable_cloudtrail
  environment       = var.environment
  log_retention_days = var.log_retention_days
}

# ── 4. VPC ────────────────────────────────────────────────────────────────────
module "vpc" {
  source = "./modules/vpc"

  name_prefix              = local.name_prefix
  tags                     = local.common_tags
  vpc_cidr                 = var.vpc_cidr
  public_subnet_cidrs      = var.public_subnet_cidrs
  private_app_subnet_cidrs = var.private_app_subnet_cidrs
  private_db_subnet_cidrs  = var.private_db_subnet_cidrs
  availability_zones       = var.availability_zones
  eks_cluster_name         = local.eks_cluster_name
  enable_vpc_endpoints     = var.enable_vpc_endpoints
  cloudwatch_kms_key_arn   = module.kms.key_arns["cloudwatch"]
}

# ── 5. ECR ────────────────────────────────────────────────────────────────────
module "ecr" {
  source = "./modules/ecr"

  name_prefix             = local.name_prefix
  tags                    = local.common_tags
  repositories            = var.ecr_repositories
  kms_key_arn             = module.kms.key_arns["ecr"]
  image_tag_mutability    = var.ecr_image_tag_mutability
  lifecycle_tagged_count  = var.ecr_lifecycle_tagged_count
  eks_node_role_arn       = module.eks.node_role_arn
  github_actions_role_arn = module.iam.github_actions_role_arn
}

# ── 6. EKS Cluster ────────────────────────────────────────────────────────────
module "eks" {
  source = "./modules/eks"

  name_prefix               = local.name_prefix
  cluster_name              = local.eks_cluster_name
  cluster_version           = var.eks_cluster_version
  tags                      = local.common_tags
  vpc_id                    = module.vpc.vpc_id
  private_subnet_ids        = module.vpc.private_app_subnet_ids
  kms_key_arn               = module.kms.key_arns["eks"]
  node_instance_types       = var.eks_node_instance_types
  node_desired_size         = var.eks_node_desired_size
  node_min_size             = var.eks_node_min_size
  node_max_size             = var.eks_node_max_size
  node_disk_size_gb         = var.eks_node_disk_size_gb
  public_access_cidrs       = var.eks_public_access_cidrs
  enable_public_endpoint    = var.eks_enable_public_endpoint
  cloudwatch_log_group_name = module.cloudwatch.eks_log_group_name
  additional_node_sg_ids    = [module.vpc.node_security_group_id]
}

# ── 7. IAM (GitHub OIDC + Actions Role) ───────────────────────────────────────
module "iam" {
  source = "./modules/iam"

  name_prefix         = local.name_prefix
  tags                = local.common_tags
  account_id          = local.account_id
  region              = local.region
  github_org          = var.github_org
  github_repositories = var.github_repositories
  ecr_repository_arns = module.ecr.repository_arns
  eks_cluster_name    = local.eks_cluster_name
}

# ── 8. IRSA (Agent Pod Role) ──────────────────────────────────────────────────
module "irsa" {
  source = "./modules/irsa"

  name_prefix          = local.name_prefix
  tags                 = local.common_tags
  account_id           = local.account_id
  region               = local.region
  oidc_provider_url    = module.eks.oidc_provider_url
  oidc_provider_arn    = module.eks.oidc_provider_arn
  k8s_namespace        = local.k8s_namespace
  service_account_name = local.agent_service_account
  sns_topic_arn        = module.sns.topic_arn
  kms_key_arns         = module.kms.key_arns
}

# ── 9. ALB Controller IAM ─────────────────────────────────────────────────────
module "alb" {
  source = "./modules/alb"

  name_prefix          = local.name_prefix
  tags                 = local.common_tags
  vpc_id               = module.vpc.vpc_id
  account_id           = local.account_id
  oidc_provider_url    = module.eks.oidc_provider_url
  oidc_provider_arn    = module.eks.oidc_provider_arn
}

# ── 10. WAF ───────────────────────────────────────────────────────────────────
module "waf" {
  source = "./modules/waf"

  name_prefix = local.name_prefix
  tags        = local.common_tags
  environment = var.environment
  rate_limit  = var.environment == "prod" ? 2000 : 5000
}

# ── 11. Route53 ───────────────────────────────────────────────────────────────
# This module ONLY creates/looks up the hosted zone.
# The CloudFront ALIAS record is created below as a standalone resource to
# avoid: zone → ACM → CloudFront → zone (circular dependency).
module "route53" {
  source = "./modules/route53"

  count = local.has_domain ? 1 : 0

  name_prefix        = local.name_prefix
  tags               = local.common_tags
  domain_name        = var.domain_name
  subdomain          = var.subdomain
  create_hosted_zone = var.create_hosted_zone
}

# ── 12. ACM Certificate ───────────────────────────────────────────────────────
module "acm" {
  source = "./modules/acm"

  count = local.has_domain ? 1 : 0

  name_prefix    = local.name_prefix
  tags           = local.common_tags
  domain_name    = var.domain_name
  subdomain      = var.subdomain
  hosted_zone_id = local.has_domain ? module.route53[0].hosted_zone_id : ""
}

# ── 13. CloudFront ────────────────────────────────────────────────────────────
# Only created when enable_cloudfront = true AND alb_dns_name is set.
# Two-phase deployment: run terraform apply once after Phase 3 to create this.
module "cloudfront" {
  source = "./modules/cloudfront"

  count = local.deploy_cloudfront ? 1 : 0

  name_prefix     = local.name_prefix
  tags            = local.common_tags
  alb_dns_name    = var.alb_dns_name
  waf_web_acl_arn = module.waf.web_acl_arn
  acm_cert_arn    = local.has_domain ? module.acm[0].certificate_arn : ""
  domain_name     = local.has_domain ? "${var.subdomain}.${var.domain_name}" : ""
  price_class     = var.cloudfront_price_class
}

# ── CloudFront ALIAS Record ────────────────────────────────────────────────────
# Created here (not in the route53 module) to break the circular dependency.
# Dependency chain now is: zone → ACM → CloudFront → (this record)
resource "aws_route53_record" "cloudfront_alias" {
  count = local.deploy_cloudfront && local.has_domain ? 1 : 0

  zone_id = module.route53[0].hosted_zone_id
  name    = "${var.subdomain}.${var.domain_name}"
  type    = "A"

  alias {
    name                   = module.cloudfront[0].domain_name
    zone_id                = module.cloudfront[0].hosted_zone_id
    evaluate_target_health = false
  }
}

# ── 14. Secrets Manager ───────────────────────────────────────────────────────
# Application secrets that the agent reads via IRSA at runtime.

resource "aws_secretsmanager_secret" "bedrock_model_id" {
  name        = "/${local.name_prefix}/bedrock/model-id"
  description = "Bedrock model ID used by the KubePilot agent for RCA generation."
  kms_key_id  = module.kms.key_arns["secrets-manager"]

  # Longer recovery window in prod to prevent accidental permanent deletion.
  recovery_window_in_days = var.environment == "prod" ? 30 : 7

  tags = merge(local.common_tags, {
    Name    = "${local.name_prefix}-secret-bedrock-model-id"
    Service = "agent"
  })
}

resource "aws_secretsmanager_secret_version" "bedrock_model_id" {
  secret_id     = aws_secretsmanager_secret.bedrock_model_id.id
  secret_string = var.bedrock_model_id
}

resource "aws_secretsmanager_secret" "sns_topic_arn" {
  name        = "/${local.name_prefix}/sns/topic-arn"
  description = "SNS topic ARN for KubePilot incident notifications."
  kms_key_id  = module.kms.key_arns["secrets-manager"]

  recovery_window_in_days = var.environment == "prod" ? 30 : 7

  tags = merge(local.common_tags, {
    Name    = "${local.name_prefix}-secret-sns-topic-arn"
    Service = "observability-agent"
  })
}

resource "aws_secretsmanager_secret_version" "sns_topic_arn" {
  secret_id     = aws_secretsmanager_secret.sns_topic_arn.id
  secret_string = module.sns.topic_arn
}
