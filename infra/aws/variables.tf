variable "region" {
  type    = string
  default = "us-east-1"
}

variable "name" {
  description = "Cluster name, and prefix for everything else."
  type        = string
  default     = "shop"
}

variable "vpc_cidr" {
  type    = string
  default = "10.1.0.0/16"
}

variable "public_subnets" {
  description = "One per availability zone."
  type        = list(string)
  default     = ["10.1.101.0/24", "10.1.102.0/24"]
}

variable "private_subnets" {
  description = "One per availability zone."
  type        = list(string)
  default     = ["10.1.1.0/24", "10.1.2.0/24"]
}

variable "kubernetes_version" {
  type    = string
  default = "1.36"
}

variable "node_instance_type" {
  type    = string
  default = "t3.large"
}

variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "db_public_access" {
  description = "true puts the database in the public subnets with a public address, so tools like DBeaver can connect from the IPs in db_allowed_cidrs. Switching recreates the database (its data is lost)."
  type        = bool
  default     = false
}

variable "db_allowed_cidrs" {
  description = "IPs allowed to reach the database when db_public_access is true, e.g. [\"203.0.113.10/32\"]."
  type        = list(string)
  default     = []
}

variable "admin_principal_arns" {
  description = "Extra IAM users or roles that need kubectl. Leave out whoever runs terraform apply: they are already an admin, and adding them again fails."
  type        = list(string)
  default     = []
}

variable "github_repository" {
  description = "The only repo whose main branch may push images."
  type        = string
  default     = "bkrrajmali/shop-devops"
}

variable "create_github_oidc_provider" {
  description = "An AWS account can hold only one GitHub login provider. Leave false if another project already made it."
  type        = bool
  default     = false
}
