data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
}

# ---------- VPC ----------
module "vpc" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/vpc?ref=v1.1.0"

  vpc_name = "${var.name}-vpc"
  vpc_cidr = var.vpc_cidr
}

# ---------- Internet gateway ----------
module "internet_gateway" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/internet-gateway?ref=v1.1.0"

  name   = "${var.name}-igw"
  vpc_id = module.vpc.vpc_id
}

# ---------- Public subnets: EKS node, and the load balancer later ----------
module "public_subnets" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/subnet?ref=v1.1.0"

  name                    = "${var.name}-public"
  vpc_id                  = module.vpc.vpc_id
  cidr_blocks             = var.public_subnets
  azs                     = local.azs
  map_public_ip_on_launch = true
  subnet_tags             = { "kubernetes.io/role/elb" = "1" }
}

# ---------- Private subnets: database. No route to the internet ----------
module "private_subnets" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/subnet?ref=v1.1.0"

  name        = "${var.name}-private"
  vpc_id      = module.vpc.vpc_id
  cidr_blocks = var.private_subnets
  azs         = local.azs
}

# ---------- Public route table ----------
module "public_route_table" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/route-table?ref=v1.1.0"

  name       = "${var.name}-public"
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.public_subnets.subnet_ids
  routes     = [{ cidr_block = "0.0.0.0/0", gateway_id = module.internet_gateway.internet_gateway_id }]
}

# ---------- Image repositories, one per service ----------
module "ecr" {
  source   = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/ecr?ref=v1.1.0"
  for_each = toset(["frontend", "products", "orders", "payments"])

  name             = "${var.name}/${each.value}"
  keep_last_images = 5
}

# ---------- EKS cluster role ----------
module "eks_cluster_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-role?ref=v1.1.0"

  name        = "${var.name}-cluster-role"
  policy_arns = ["arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"]

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

# ---------- EKS cluster ----------
module "eks_cluster" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-cluster?ref=v1.1.0"

  cluster_name       = var.name
  kubernetes_version = var.kubernetes_version
  cluster_role_arn   = module.eks_cluster_role.role_arn
  subnet_ids         = module.private_subnets.subnet_ids
}

# ---------- EKS node role ----------
module "eks_node_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-role?ref=v1.1.0"

  name = "${var.name}-node-role"
  policy_arns = [
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly",
  ]

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# ---------- EKS node ----------
module "eks_node_group" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-node-group?ref=v1.1.0"

  cluster_name       = module.eks_cluster.cluster_name
  node_group_name    = "${var.name}-nodes"
  node_role_arn      = module.eks_node_role.role_arn
  subnet_ids         = module.public_subnets.subnet_ids
  kubernetes_version = var.kubernetes_version
  instance_types     = [var.node_instance_type]
  min_size           = 1
  desired_size       = 1
  max_size           = 2

  # The node needs the internet route in place before it can join.
  depends_on = [module.public_route_table]
}

# ---------- EKS add-ons ----------
module "eks_addons" {
  source   = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-addon?ref=v1.1.0"
  for_each = toset(["vpc-cni", "kube-proxy", "coredns"])

  cluster_name       = module.eks_node_group.cluster_name # waits for the node
  kubernetes_version = var.kubernetes_version
  addon_name         = each.value
}

# ---------- kubectl access for extra users ----------
module "eks_admin_access" {
  source   = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-access-entry?ref=v1.1.0"
  for_each = toset(var.admin_principal_arns)

  cluster_name  = module.eks_cluster.cluster_name
  principal_arn = each.value
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
}

# ---------- PostgreSQL: reachable from the cluster ----------
# Private by default. With db_public_access = true it moves to the public
# subnets and also accepts the IPs in db_allowed_cidrs (e.g. your desktop).
module "rds" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/rds?ref=2c431bc7593e8e709d3ee498241fb33fa30a86f3"  # rds public-access change; can become ?ref=v1.3.0 once that tag exists

  name                      = "${var.name}-db"
  db_name                   = "shop"
  username                  = "shop"
  engine_version            = "17"
  instance_class            = var.db_instance_class
  vpc_id                    = module.vpc.vpc_id
  subnet_ids                = var.db_public_access ? module.public_subnets.subnet_ids : module.private_subnets.subnet_ids
  allowed_security_group_id = module.eks_cluster.cluster_security_group_id
  publicly_accessible       = var.db_public_access
  allowed_cidr_blocks       = var.db_public_access ? var.db_allowed_cidrs : []

  # Practice only: destroy deletes the data and the password at once.
  skip_final_snapshot  = true
  secret_recovery_days = 0
}
