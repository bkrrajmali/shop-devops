# What Phase 4 needs: a role for GitHub Actions and a role for the load balancer controller.
# Neither uses stored AWS keys.

# ---------- Lets pods in this cluster use IAM roles ----------
module "eks_oidc_provider" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-oidc-provider?ref=v1.1.0"

  url = module.eks_cluster.oidc_issuer_url
}

# ---------- Load balancer controller ----------
module "alb_controller_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/irsa-role?ref=v1.1.0"

  name               = "${var.name}-alb-controller"
  oidc_provider_arn  = module.eks_oidc_provider.oidc_provider_arn
  oidc_issuer_url    = module.eks_cluster.oidc_issuer_url
  service_accounts   = ["kube-system:aws-load-balancer-controller"]
  inline_policy_json = file("${path.module}/policies/aws-load-balancer-controller.json")
}

# ---------- GitHub Actions: may push images to these four repositories, nothing else ----------

# Repos created after 15 July 2026 identify themselves to AWS with their numeric IDs:
# repo:OWNER@OWNER_ID/REPO@REPO_ID:ref:refs/heads/main
data "http" "github_repo" {
  url = "https://api.github.com/repos/${var.github_repository}"

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "GitHub didn't return ${var.github_repository}. Check the name and that the repo is public, then try again."
    }
  }
}

locals {
  github = jsondecode(data.http.github_repo.response_body)
}

module "github_actions_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/github-actions-deploy-role?ref=v1.1.0"

  name                 = "${var.name}-github-actions"
  github_repository    = "${local.github.owner.login}@${local.github.owner.id}/${local.github.name}@${local.github.id}"
  github_branch        = "main"
  create_oidc_provider = var.create_github_oidc_provider
  ecr_repository_arns  = [for repo in module.ecr : repo.ecr_arn]
  eks_cluster_name     = module.eks_cluster.cluster_name
}
