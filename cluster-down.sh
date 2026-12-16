#!/usr/bin/env bash
# Removes the shop and its load balancer, then destroys the AWS infrastructure.
set -euo pipefail
cd "$(dirname "$0")"
region=$(terraform -chdir=infra/aws output -raw region)
cluster=$(terraform -chdir=infra/aws output -raw cluster_name)
aws eks update-kubeconfig --region "$region" --name "$cluster" --alias "$cluster" >/dev/null
k() { kubectl --context "$cluster" "$@"; }

# Terraform didn't make the load balancer, so it has to go first or the VPC can't be deleted.
echo "Removing the shop and its load balancer"
if k get crd applications.argoproj.io >/dev/null 2>&1; then
  k delete application shop -n argocd --ignore-not-found --timeout=5m
fi
k delete ingress --all -n shop --ignore-not-found --timeout=5m

terraform -chdir=infra/aws destroy
