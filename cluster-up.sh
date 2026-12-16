#!/usr/bin/env bash
# Installs what the cluster needs, then deploys the shop. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")"
for tool in aws kubectl helm terraform python3; do
  command -v "$tool" >/dev/null || { echo "Please install $tool first."; exit 1; }
done
tf() { terraform -chdir=infra/aws output -raw "$1"; }

region=$(tf region); cluster=$(tf cluster_name); vpc=$(tf vpc_id)
role=$(tf alb_controller_role_arn); db_host=$(tf db_host); secret=$(tf db_secret_name)

if grep -q '^  tag: ""' helm/shop/values.yaml; then
  echo "There are no images yet. Run the 'Build and release' workflow on GitHub, then: git pull"
  exit 1
fi

# Use a context of its own, so this can't touch another cluster.
aws eks update-kubeconfig --region "$region" --name "$cluster" --alias "$cluster" >/dev/null
k() { kubectl --context "$cluster" "$@"; }
h() { helm --kube-context "$cluster" "$@"; }

echo "1/4 Load balancer controller"
h upgrade --install aws-load-balancer-controller aws-load-balancer-controller \
  --repo https://aws.github.io/eks-charts --version 3.8.0 --namespace kube-system \
  --set clusterName="$cluster" --set region="$region" --set vpcId="$vpc" --set replicaCount=1 \
  --set-string "serviceAccount.annotations.eks\.amazonaws\.com/role-arn=$role" \
  --wait --timeout 5m >/dev/null

echo "2/4 Argo CD"
h upgrade --install argocd argo-cd \
  --repo https://argoproj.github.io/argo-helm --version 10.20.12 --namespace argocd --create-namespace \
  --set dex.enabled=false --set notifications.enabled=false --set applicationSet.replicas=0 \
  --wait --timeout 10m >/dev/null

echo "3/4 Database login"
k create namespace shop --dry-run=client -o yaml | k apply -f - >/dev/null
aws secretsmanager get-secret-value --region "$region" --secret-id "$secret" --query SecretString --output text |
  DB_HOST="$db_host" python3 -c '
import json, os, sys
login = json.load(sys.stdin)
print("postgresql://{}:{}@{}:5432/shop?sslmode=require".format(login["username"], login["password"], os.environ["DB_HOST"]), end="")' |
  k create secret generic shop-database -n shop --from-file=DATABASE_URL=/dev/stdin --dry-run=client -o yaml |
  k apply --server-side --force-conflicts -f - >/dev/null

echo "4/4 The shop"
k apply -f argocd/shop.yaml >/dev/null
for _ in $(seq 60); do
  k get deployment frontend -n shop >/dev/null 2>&1 && break
  sleep 5
done
k rollout status deployment -n shop --timeout=5m
for _ in $(seq 60); do
  address=$(k get ingress shop -n shop -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
  [ -n "$address" ] && break
  sleep 5
done
echo
if [ -z "${address:-}" ]; then
  echo "The load balancer has no address yet. Check: kubectl describe ingress shop -n shop"
  exit 1
fi
echo "Shop: http://$address   (a new address can take a few minutes to open)"
