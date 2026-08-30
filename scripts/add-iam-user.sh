#!/usr/bin/env bash
# =============================================================================
# add-iam-user.sh
# Maps an AWS IAM user to a Kubernetes RBAC group
# Usage: ./add-iam-user.sh <account-id> <username> <k8s-group>
# Example: ./add-iam-user.sh 123456789012 devuser system:masters
# =============================================================================
set -euo pipefail

CLUSTER_NAME="eks-learning"
REGION="us-east-1"

ACCOUNT_ID="${1:?Usage: $0 <account-id> <username> <k8s-group>}"
USERNAME="${2:?Usage: $0 <account-id> <username> <k8s-group>}"
K8S_GROUP="${3:?Usage: $0 <account-id> <username> <k8s-group>}"

ARN="arn:aws:iam::${ACCOUNT_ID}:user/${USERNAME}"

echo "==> Mapping IAM user to Kubernetes group..."
echo "    ARN      : $ARN"
echo "    K8s group: $K8S_GROUP"

eksctl create iamidentitymapping \
  --cluster "$CLUSTER_NAME" \
  --region "$REGION" \
  --arn "$ARN" \
  --group "$K8S_GROUP" \
  --username "$USERNAME"

echo ""
echo "✅ Done! Verify with:"
echo "   kubectl describe configmap aws-auth -n kube-system"
