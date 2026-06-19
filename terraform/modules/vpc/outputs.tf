output "vpc_id" {
  description = "VPC ID."
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "VPC primary CIDR block."
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs (ALB + NAT)."
  value       = aws_subnet.public[*].id
}

output "private_app_subnet_ids" {
  description = "Private application subnet IDs (EKS worker nodes)."
  value       = aws_subnet.private_app[*].id
}

output "private_db_subnet_ids" {
  description = "Private DB subnet IDs (reserved for Phase 8)."
  value       = aws_subnet.private_db[*].id
}

output "nat_gateway_id" {
  description = "NAT Gateway ID."
  value       = aws_nat_gateway.main.id
}

output "nat_gateway_ip" {
  description = "Elastic IP address of the NAT Gateway."
  value       = aws_eip.nat.public_ip
}

output "alb_security_group_id" {
  description = "Security group ID for the ALB. Pass this to Ingress annotation: alb.ingress.kubernetes.io/security-groups."
  value       = aws_security_group.alb.id
}

output "node_security_group_id" {
  description = "Additional security group for EKS worker nodes."
  value       = aws_security_group.eks_nodes.id
}

output "internet_gateway_id" {
  description = "Internet Gateway ID."
  value       = aws_internet_gateway.main.id
}
