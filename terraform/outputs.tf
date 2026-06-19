# ─────────────────────────────────────────────────────────────────────────────
# outputs.tf — Root module outputs.
# These values are consumed by Phase 3 (Helm charts), Phase 4 (CI/CD), and
# Phase 5 (ArgoCD) to wire the deployed infrastructure into the application.
# ─────────────────────────────────────────────────────────────────────────────

# ── Networking ────────────────────────────────────────────────────────────────
output "vpc_id" {
  description = "VPC ID."
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs (ALB + NAT Gateway)."
  value       = module.vpc.public_subnet_ids
}

output "private_app_subnet_ids" {
  description = "Private application subnet IDs (EKS nodes)."
  value       = module.vpc.private_app_subnet_ids
}

output "nat_gateway_ip" {
  description = "NAT Gateway EIP. Whitelist this IP at external services your pods call."
  value       = module.vpc.nat_gateway_ip
}

output "alb_security_group_id" {
  description = "Security group ID for the ALB. Reference in Ingress annotation: alb.ingress.kubernetes.io/security-groups."
  value       = module.vpc.alb_security_group_id
}

# ── EKS ───────────────────────────────────────────────────────────────────────
output "eks_cluster_name" {
  description = "EKS cluster name. Use in: aws eks update-kubeconfig --name <name>"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "EKS API server endpoint."
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_version" {
  description = "Kubernetes version."
  value       = module.eks.cluster_version
}

output "eks_oidc_provider_arn" {
  description = "EKS OIDC provider ARN. Used to create IRSA roles after cluster provisioning."
  value       = module.eks.oidc_provider_arn
}

output "eks_certificate_authority_data" {
  description = "Base64-encoded cluster CA cert. Used in kubeconfig generation."
  value       = module.eks.cluster_certificate_authority_data
}

# ── Identity ─────────────────────────────────────────────────────────────────
output "agent_irsa_role_arn" {
  description = "IRSA role ARN for the KubePilot agent. Annotate the kubepilot-agent ServiceAccount with this value."
  value       = module.irsa.role_arn
}

output "alb_controller_role_arn" {
  description = "IRSA role ARN for the AWS Load Balancer Controller. Set in Helm chart values."
  value       = module.alb.controller_role_arn
}

output "github_actions_role_arn" {
  description = "GitHub Actions IAM role ARN. Set as AWS_ROLE_TO_ASSUME in GitHub Actions workflows."
  value       = module.iam.github_actions_role_arn
}

# ── ECR ───────────────────────────────────────────────────────────────────────
output "ecr_registry_id" {
  description = "ECR registry ID (AWS account ID). Used in: aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin <id>.dkr.ecr.us-east-1.amazonaws.com"
  value       = module.ecr.registry_id
}

output "ecr_repository_urls" {
  description = "Map of ECR repository name → URL. Use in Helm values.image.repository."
  value       = module.ecr.repository_urls
}

# ── SNS ───────────────────────────────────────────────────────────────────────
output "sns_incident_topic_arn" {
  description = "SNS topic ARN for incident notifications. Configure as SNS_TOPIC_ARN in the observability agent."
  value       = module.sns.topic_arn
}

# ── KMS ───────────────────────────────────────────────────────────────────────
output "kms_key_arns" {
  description = "Map of logical key name → KMS key ARN."
  value       = module.kms.key_arns
}

# ── CloudWatch ────────────────────────────────────────────────────────────────
output "cloudwatch_log_group_names" {
  description = "Application log group names. Configure as log group in Fluent Bit DaemonSet (Phase 3)."
  value       = module.cloudwatch.application_log_group_names
}

output "cloudwatch_dashboard_name" {
  description = "CloudWatch dashboard name."
  value       = module.cloudwatch.dashboard_name
}

# ── Secrets Manager ───────────────────────────────────────────────────────────
output "secret_bedrock_model_id_arn" {
  description = "Secrets Manager ARN for the Bedrock model ID secret."
  value       = aws_secretsmanager_secret.bedrock_model_id.arn
}

output "secret_sns_topic_arn_arn" {
  description = "Secrets Manager ARN for the SNS topic ARN secret."
  value       = aws_secretsmanager_secret.sns_topic_arn.arn
}

# ── CloudFront (conditional) ──────────────────────────────────────────────────
output "cloudfront_domain_name" {
  description = "CloudFront distribution domain name. Available after Phase 3 re-apply with enable_cloudfront=true."
  value       = local.deploy_cloudfront ? module.cloudfront[0].domain_name : ""
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID. Used for cache invalidation in CI/CD."
  value       = local.deploy_cloudfront ? module.cloudfront[0].distribution_id : ""
}

# ── Route53 (conditional) ────────────────────────────────────────────────────
output "route53_name_servers" {
  description = "Name servers for the hosted zone. Add these to your domain registrar when create_hosted_zone=true."
  value       = local.has_domain ? module.route53[0].name_servers : []
}

# ── Convenience — kubectl config command ──────────────────────────────────────
output "kubectl_config_command" {
  description = "Command to configure kubectl for this cluster."
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}
