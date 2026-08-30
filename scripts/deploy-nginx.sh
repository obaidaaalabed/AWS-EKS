#!/usr/bin/env bash
# =============================================================================
# deploy-nginx.sh
# Deploys nginx and waits for the LoadBalancer external IP
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

echo "==> Deploying nginx..."
kubectl apply -f "$ROOT_DIR/manifests/nginx/deployment.yaml"
kubectl apply -f "$ROOT_DIR/manifests/nginx/service.yaml"

echo "==> Waiting for pods to be ready..."
kubectl rollout status deployment/nginx-demo

echo "==> Waiting for LoadBalancer external IP (may take 1-2 min)..."
until kubectl get svc nginx-service -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null | grep -q "."; do
  echo "   Still waiting..."
  sleep 10
done

EXTERNAL_IP=$(kubectl get svc nginx-service -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
echo ""
echo "✅ Nginx is live at: http://$EXTERNAL_IP"
