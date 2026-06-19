output "cluster_id" {
  description = "EKS cluster ID."
  value       = aws_eks_cluster.main.id
}

output "cluster_arn" {
  description = "EKS cluster ARN."
  value       = aws_eks_cluster.main.arn
}

output "cluster_name" {
  description = "EKS cluster name."
  value       = aws_eks_cluster.main.name
}

output "cluster_endpoint" {
  description = "EKS API server endpoint URL."
  value       = aws_eks_cluster.main.endpoint
}

output "cluster_version" {
  description = "Kubernetes version running on the cluster."
  value       = aws_eks_cluster.main.version
}

output "cluster_certificate_authority_data" {
  description = "Base64-encoded certificate authority data for kubectl configuration."
  value       = aws_eks_cluster.main.certificate_authority[0].data
}

output "cluster_security_group_id" {
  description = "The cluster's primary security group ID (created and managed by EKS)."
  value       = aws_eks_cluster.main.vpc_config[0].cluster_security_group_id
}

output "oidc_provider_url" {
  description = "EKS OIDC issuer URL (without https:// prefix) — used in IRSA trust policies."
  value       = replace(aws_eks_cluster.main.identity[0].oidc[0].issuer, "https://", "")
}

output "oidc_provider_arn" {
  description = "ARN of the IAM OIDC provider — used in IRSA trust policy Principal."
  value       = aws_iam_openid_connect_provider.eks.arn
}

output "node_role_arn" {
  description = "ARN of the EKS worker node IAM role — needed by ECR module to grant pull access."
  value       = aws_iam_role.eks_node.arn
}

output "node_role_name" {
  description = "Name of the EKS worker node IAM role."
  value       = aws_iam_role.eks_node.name
}
