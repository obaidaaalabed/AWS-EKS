#!/usr/bin/env bash
# =============================================================================
# cleanup.sh
# Deletes all resources to avoid AWS charges
# =============================================================================
set -euo pipefail

CLUSTER_NAME="eks-learning"
REGION="us-east-1"

echo "⚠️  This will DELETE the cluster and all its resources."
read -r -p "Are you sure? (yes/no): " CONFIRM

if [[ "$CONFIRM" != "yes" ]]; then
  echo "Aborted."
  exit 0
fi

echo "==> Deleting nginx resources..."
kubectl delete -f manifests/nginx/ --ignore-not-found
kubectl delete -f manifests/hpa/ --ignore-not-found

echo "==> Deleting EKS cluster (this takes ~10 min)..."
eksctl delete cluster \
  --name "$CLUSTER_NAME" \
  --region "$REGION"

echo ""
echo "✅ Cluster deleted. No more charges."
