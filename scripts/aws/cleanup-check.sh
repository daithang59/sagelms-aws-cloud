#!/bin/bash
set -euo pipefail

# ==============================================================================
# SageLMS AWS Cleanup & Cost Control Verification
# ==============================================================================

REGION="${AWS_REGION:-ap-southeast-1}"
NAME_PREFIX="${1:-sagelms-dev}"

echo "============================================="
echo "Checking Active Resources for: $NAME_PREFIX in $REGION"
echo "============================================="

# 1. Check NAT Gateways
echo -n "Active NAT Gateways: "
aws ec2 describe-nat-gateways --region "$REGION" --filter "Name=tag:Name,Values=*${NAME_PREFIX}*" "Name=state,Values=available,pending" --query "NatGateways[*].NatGatewayId" --output text || echo "None"

# 2. Check Load Balancers
echo -n "Active ALBs: "
aws elbv2 describe-load-balancers --region "$REGION" --query "LoadBalancers[?contains(LoadBalancerName, '${NAME_PREFIX}')].LoadBalancerName" --output text || echo "None"

# 3. Check ECS Clusters
echo -n "Active ECS Clusters: "
aws ecs list-clusters --region "$REGION" --query "clusterArns[?contains(@, '${NAME_PREFIX}')]" --output text || echo "None"

# 4. Check RDS Instances
echo -n "Active RDS Instances: "
aws rds describe-db-instances --region "$REGION" --query "DBInstances[?contains(DBInstanceIdentifier, '${NAME_PREFIX}')].DBInstanceIdentifier" --output text || echo "None"

# 5. Check ElastiCache Clusters
echo -n "Active ElastiCache Clusters: "
aws elasticache describe-cache-clusters --region "$REGION" --query "CacheClusters[?contains(CacheClusterId, '${NAME_PREFIX}')].CacheClusterId" --output text || echo "None"

echo "============================================="
echo "Cost control check completed."
echo "============================================="
