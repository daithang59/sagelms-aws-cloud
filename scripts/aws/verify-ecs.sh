#!/bin/bash
set -euo pipefail

# ==============================================================================
# Verify ECS Fargate Services Status
# ==============================================================================

CLUSTER_NAME="${1:-sagelms-dev-ecs}"
REGION="${AWS_REGION:-ap-southeast-1}"

echo "============================================="
echo "Checking ECS Cluster: $CLUSTER_NAME ($REGION)"
echo "============================================="

SERVICES=(
  "web"
  "gateway"
  "auth-service"
  "course-service"
  "content-service"
  "progress-service"
  "assessment-service"
  "challenge-service"
  "ai-tutor-service"
)

for svc in "${SERVICES[@]}"; do
  STATUS=$(aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$svc" --region "$REGION" --query "services[0].status" --output text 2>/dev/null || echo "MISSING")
  RUNNING=$(aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$svc" --region "$REGION" --query "services[0].runningCount" --output text 2>/dev/null || echo "0")
  DESIRED=$(aws ecs describe-services --cluster "$CLUSTER_NAME" --services "$svc" --region "$REGION" --query "services[0].desiredCount" --output text 2>/dev/null || echo "0")

  printf "%-25s | Status: %-10s | Tasks: %s/%s\n" "$svc" "$STATUS" "$RUNNING" "$DESIRED"
done

echo "============================================="
