output "configure_kubectl" {
  description = "Run this to connect kubectl to the cluster."
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks_cluster.cluster_name}"
}

output "ecr_repository_urls" {
  value = { for name, repo in module.ecr : name => repo.repository_url }
}

output "db_host" {
  value = module.rds.host
}

output "db_name" {
  value = module.rds.db_name
}

output "db_secret_name" {
  description = "Secrets Manager secret holding the database login."
  value       = module.rds.secret_name
}

output "cluster_name" {
  value = module.eks_cluster.cluster_name
}

output "region" {
  value = var.region
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "alb_controller_role_arn" {
  value = module.alb_controller_role.role_arn
}

output "github_actions_role_arn" {
  description = "Save this as the AWS_ROLE_ARN variable in the GitHub repo."
  value       = module.github_actions_role.role_arn
}
