# ─────────────────────────────────────────────────────────────────────────────
# modules/eks/main.tf
#
# Provisions:
#   - EKS cluster with KMS secret encryption + control plane logging
#   - IAM roles for cluster and worker nodes
#   - Managed node group (t3.medium, private subnets)
#   - OIDC provider (needed for IRSA and ALB Controller)
#   - Core add-ons: coredns, kube-proxy, vpc-cni, ebs-csi-driver,
#     amazon-cloudwatch-observability (Container Insights)
# ─────────────────────────────────────────────────────────────────────────────

# ── Cluster IAM Role ──────────────────────────────────────────────────────────
data "aws_iam_policy_document" "eks_cluster_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "eks_cluster" {
  name               = "${var.name_prefix}-eks-cluster-role"
  assume_role_policy = data.aws_iam_policy_document.eks_cluster_assume.json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-eks-cluster-role"
  })
}

resource "aws_iam_role_policy_attachment" "cluster_policy" {
  role       = aws_iam_role.eks_cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role_policy_attachment" "vpc_resource_controller" {
  # Required for the cluster to manage ENIs for nodes and pods.
  role       = aws_iam_role.eks_cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSVPCResourceController"
}

# ── EKS Cluster ───────────────────────────────────────────────────────────────
resource "aws_eks_cluster" "main" {
  name     = var.cluster_name
  version  = var.cluster_version
  role_arn = aws_iam_role.eks_cluster.arn

  vpc_config {
    subnet_ids              = var.private_subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = var.enable_public_endpoint
    public_access_cidrs     = var.enable_public_endpoint ? var.public_access_cidrs : []
  }

  # Encrypt Kubernetes secrets with a customer-managed KMS key.
  encryption_config {
    provider {
      key_arn = var.kms_key_arn
    }
    resources = ["secrets"]
  }

  # Ship all control plane log types to CloudWatch.
  # The log group must exist before the cluster (pre-created in cloudwatch module).
  enabled_cluster_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler",
  ]

  tags = merge(var.tags, {
    Name = var.cluster_name
  })

  depends_on = [
    aws_iam_role_policy_attachment.cluster_policy,
    aws_iam_role_policy_attachment.vpc_resource_controller,
  ]

  lifecycle {
    # Cluster version upgrades require a controlled workflow — prevent accidental downgrades.
    ignore_changes = [version]
  }
}

# ── OIDC Provider ─────────────────────────────────────────────────────────────
# Required for IRSA (IAM Roles for Service Accounts) so pods can authenticate
# to AWS APIs without long-lived credentials.

data "tls_certificate" "eks" {
  # Fetch the TLS certificate chain from the cluster's OIDC issuer URL.
  # The thumbprint is required when registering the OIDC provider.
  url = aws_eks_cluster.main.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "eks" {
  url = aws_eks_cluster.main.identity[0].oidc[0].issuer

  client_id_list = ["sts.amazonaws.com"]

  # Thumbprint of the root CA that signed the OIDC issuer's TLS cert.
  thumbprint_list = [data.tls_certificate.eks.certificates[0].sha1_fingerprint]

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-eks-oidc-provider"
  })
}

# ── Node IAM Role ─────────────────────────────────────────────────────────────
data "aws_iam_policy_document" "node_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "eks_node" {
  name               = "${var.name_prefix}-eks-node-role"
  assume_role_policy = data.aws_iam_policy_document.node_assume.json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-eks-node-role"
  })
}

resource "aws_iam_role_policy_attachment" "worker_node_policy" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "eks_cni_policy" {
  # Required for the vpc-cni add-on to assign pod IPs.
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role_policy_attachment" "ecr_readonly" {
  # Nodes need read access to ECR to pull container images.
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  # Required for the CloudWatch Container Insights add-on.
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy_attachment" "ebs_csi" {
  # Required for the EBS CSI driver add-on to provision PersistentVolumes.
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

# ── Managed Node Group ────────────────────────────────────────────────────────
resource "aws_eks_node_group" "main" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "${var.name_prefix}-node-group"
  node_role_arn   = aws_iam_role.eks_node.arn
  subnet_ids      = var.private_subnet_ids
  instance_types  = var.node_instance_types
  disk_size       = var.node_disk_size_gb

  scaling_config {
    desired_size = var.node_desired_size
    min_size     = var.node_min_size
    max_size     = var.node_max_size
  }

  update_config {
    # Allow one node to be unavailable during a rolling update.
    max_unavailable = 1
  }

  labels = {
    role        = "worker"
    environment = split("-", var.name_prefix)[1]
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-node-group"
  })

  depends_on = [
    aws_iam_role_policy_attachment.worker_node_policy,
    aws_iam_role_policy_attachment.eks_cni_policy,
    aws_iam_role_policy_attachment.ecr_readonly,
    aws_iam_role_policy_attachment.cloudwatch_agent,
    aws_iam_role_policy_attachment.ebs_csi,
  ]

  lifecycle {
    # Desired size is managed by Cluster Autoscaler at runtime.
    ignore_changes = [scaling_config[0].desired_size]
  }
}

# ── EKS Add-ons ───────────────────────────────────────────────────────────────
# Add-ons are installed as managed components. Versions omitted — AWS resolves
# the latest version compatible with the cluster Kubernetes version.

locals {
  # Add-ons to install. Use for_each so new entries can be added without
  # recreating the existing resource.
  eks_addons = {
    coredns                = {}
    kube-proxy             = {}
    vpc-cni                = {}
    aws-ebs-csi-driver     = {}
    amazon-cloudwatch-observability = {}
  }
}

resource "aws_eks_addon" "addons" {
  for_each = local.eks_addons

  cluster_name             = aws_eks_cluster.main.name
  addon_name               = each.key
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-addon-${each.key}"
  })

  depends_on = [aws_eks_node_group.main]
}
