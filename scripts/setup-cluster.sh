#!/usr/bin/env bash
# =============================================================================
# setup-cluster.sh
# Creates the EKS cluster using the cluster.yaml config and sets up OIDC
# =============================================================================
set -euo pipefail

CLUSTER_NAME="eks-learning"
REGION="us-east-1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

echo "==> [1/3] Creating EKS cluster..."
eksctl create cluster -f "$ROOT_DIR/cluster/cluster.yaml"

echo "==> [2/3] Associating IAM OIDC provider with the cluster..."
eksctl utils associate-iam-oidc-provider \
  --cluster "$CLUSTER_NAME" \
  --region "$REGION" \
  --approve

echo "==> [3/3] Updating kubeconfig..."
aws eks update-kubeconfig \
  --name "$CLUSTER_NAME" \
  --region "$REGION" \
  --alias "$CLUSTER_NAME"

echo ""
echo "✅ Done! Cluster is ready."
echo "   Run: kubectl get nodes"
