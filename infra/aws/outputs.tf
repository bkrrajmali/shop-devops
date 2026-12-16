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

output "db_secret_name" {
  description = "Secrets Manager secret holding the database login."
  value       = module.rds.secret_name
}
