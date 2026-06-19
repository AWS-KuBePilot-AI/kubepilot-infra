# ─────────────────────────────────────────────────────────────────────────────
# modules/vpc/main.tf
#
# Provisions the full network layer for KubePilot AI:
#   - VPC with DNS resolution enabled
#   - 2 public subnets (ALB + NAT Gateway)
#   - 2 private-app subnets (EKS worker nodes)
#   - 2 private-db subnets (reserved — Phase 8 ElastiCache)
#   - Internet Gateway + single NAT Gateway (cost-optimised; Phase 8 adds second NAT if HA required)
#   - Route tables with correct default routes
#   - Security groups for ALB and EKS nodes
#   - VPC interface endpoints (ECR, CloudWatch, Bedrock, Secrets Manager) so pods
#     in private subnets do not route through NAT for AWS API calls
# ─────────────────────────────────────────────────────────────────────────────

# ── VPC ───────────────────────────────────────────────────────────────────────
resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr

  # Both DNS flags are required for EKS nodes to resolve the API endpoint
  # and for Kubernetes service discovery to work inside the cluster.
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-vpc"
  })
}

# ── Internet Gateway ──────────────────────────────────────────────────────────
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-igw"
  })
}

# ── Public Subnets ─────────────────────────────────────────────────────────────
# count = 2, one per AZ. Public subnets host the NAT Gateway and the ALB.
# map_public_ip_on_launch is intentionally false — the ALB gets an EIP
# through the Load Balancer Controller, not auto-assignment.
resource "aws_subnet" "public" {
  count = length(var.public_subnet_cidrs)

  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = false

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-public-${var.availability_zones[count.index]}"
    # Required so the AWS Load Balancer Controller knows to use these subnets for internet-facing ALBs.
    "kubernetes.io/role/elb"                      = "1"
    "kubernetes.io/cluster/${var.eks_cluster_name}" = "shared"
  })
}

# ── Private Application Subnets ────────────────────────────────────────────────
# EKS worker nodes run here. No public IP — all outbound traffic goes via NAT.
resource "aws_subnet" "private_app" {
  count = length(var.private_app_subnet_cidrs)

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_app_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-private-app-${var.availability_zones[count.index]}"
    # Required so the Load Balancer Controller can use these subnets for internal target groups.
    "kubernetes.io/role/internal-elb"             = "1"
    "kubernetes.io/cluster/${var.eks_cluster_name}" = "shared"
  })
}

# ── Private DB Subnets ────────────────────────────────────────────────────────
# Reserved for Phase 8 (ElastiCache). No route to the internet.
resource "aws_subnet" "private_db" {
  count = length(var.private_db_subnet_cidrs)

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_db_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-private-db-${var.availability_zones[count.index]}"
    Tier = "database"
  })
}

# ── NAT Gateway ───────────────────────────────────────────────────────────────
# Single NAT Gateway in the first public subnet. Cost-optimised for dev/prod.
# Phase 8 adds a second NAT Gateway for full AZ-redundant outbound traffic.
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-nat-eip"
  })

  depends_on = [aws_internet_gateway.main]
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-nat"
  })

  depends_on = [aws_internet_gateway.main]
}

# ── Route Tables ──────────────────────────────────────────────────────────────

# Public route table: 0.0.0.0/0 → Internet Gateway
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-rt-public"
  })
}

resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Private route table: 0.0.0.0/0 → NAT Gateway (outbound only, no inbound)
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-rt-private"
  })
}

resource "aws_route_table_association" "private_app" {
  count          = length(aws_subnet.private_app)
  subnet_id      = aws_subnet.private_app[count.index].id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_db" {
  count          = length(aws_subnet.private_db)
  subnet_id      = aws_subnet.private_db[count.index].id
  route_table_id = aws_route_table.private.id
}

# ── Security Groups ────────────────────────────────────────────────────────────

# ALB security group — referenced by the Ingress annotation
# kubernetes.io/ingress.class: alb
# alb.ingress.kubernetes.io/security-groups: <sg-id>
resource "aws_security_group" "alb" {
  name        = "${var.name_prefix}-sg-alb"
  description = "Controls traffic to the Application Load Balancer provisioned by the ALB Controller."
  vpc_id      = aws_vpc.main.id

  dynamic "ingress" {
    for_each = [80, 443]
    content {
      description = "Allow HTTP/HTTPS from internet"
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }

  egress {
    description = "Allow all outbound to EKS nodes"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-sg-alb"
  })
}

# EKS node security group — allows node-to-node + control plane communication.
# The EKS module adds its own managed security group on top of this one.
resource "aws_security_group" "eks_nodes" {
  name        = "${var.name_prefix}-sg-eks-nodes"
  description = "Allows intra-cluster and ALB-to-node traffic for EKS worker nodes."
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Allow all intra-node traffic (kubelet, CNI, service mesh probes)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

  ingress {
    description     = "Allow ALB to forward traffic to NodePort services"
    from_port       = 30000
    to_port         = 32767
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "Allow all outbound (ECR pull, AWS APIs, NAT)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-sg-eks-nodes"
  })
}

# VPC endpoint security group — allows HTTPS from the private subnets
resource "aws_security_group" "vpc_endpoints" {
  count = var.enable_vpc_endpoints ? 1 : 0

  name        = "${var.name_prefix}-sg-vpc-endpoints"
  description = "Allows HTTPS from private app subnets to reach interface VPC endpoints."
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Allow HTTPS from private subnets to interface endpoints"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.private_app_subnet_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-sg-vpc-endpoints"
  })
}

# ── VPC Endpoints ─────────────────────────────────────────────────────────────
# Interface endpoints eliminate NAT Gateway costs and latency when pods in
# private subnets call AWS APIs (ECR, CloudWatch, Bedrock, Secrets Manager).

locals {
  # Interface endpoints: each needs a subnet, SG, and private DNS.
  # Service names are static for us-east-1 (enforced by provider variable validation).
  interface_endpoints = var.enable_vpc_endpoints ? {
    ecr_api = {
      service_name = "com.amazonaws.us-east-1.ecr.api"
      name         = "ecr-api"
    }
    ecr_dkr = {
      service_name = "com.amazonaws.us-east-1.ecr.dkr"
      name         = "ecr-dkr"
    }
    logs = {
      service_name = "com.amazonaws.us-east-1.logs"
      name         = "cloudwatch-logs"
    }
    monitoring = {
      service_name = "com.amazonaws.us-east-1.monitoring"
      name         = "cloudwatch-monitoring"
    }
    secretsmanager = {
      service_name = "com.amazonaws.us-east-1.secretsmanager"
      name         = "secrets-manager"
    }
    bedrock_runtime = {
      service_name = "com.amazonaws.us-east-1.bedrock-runtime"
      name         = "bedrock-runtime"
    }
  } : {}
}

# S3 Gateway endpoint — free, eliminates NAT for ECR layer pulls (stored in S3)
resource "aws_vpc_endpoint" "s3" {
  count = var.enable_vpc_endpoints ? 1 : 0

  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.us-east-1.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-endpoint-s3"
  })
}

# Interface endpoints for all AWS services accessed by EKS pods
resource "aws_vpc_endpoint" "interface" {
  for_each = local.interface_endpoints

  vpc_id              = aws_vpc.main.id
  service_name        = each.value.service_name
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true
  subnet_ids          = aws_subnet.private_app[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints[0].id]

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-endpoint-${each.value.name}"
  })
}
