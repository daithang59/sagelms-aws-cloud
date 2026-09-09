#!/bin/bash
set -euo pipefail

# ==============================================================================
# SageLMS AWS Public Smoke Test Script
# Usage: ./scripts/aws/smoke-test.sh <ALB_DNS_NAME_OR_DOMAIN>
# ==============================================================================

if [ $# -lt 1 ]; then
  echo "Usage: $0 <ALB_DNS_OR_DOMAIN>"
  exit 1
fi

BASE_URL="$1"
if [[ ! "$BASE_URL" =~ ^https?:// ]]; then
  BASE_URL="http://$BASE_URL"
fi

echo "============================================="
echo "Running SageLMS Smoke Test against: $BASE_URL"
echo "============================================="

# 1. Test Web Frontend Health
echo -n "[1/4] Checking Web Frontend ($BASE_URL/healthz)... "
WEB_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/healthz" || true)
if [ "$WEB_STATUS" == "200" ]; then
  echo "PASS (HTTP 200)"
else
  echo "FAIL (HTTP $WEB_STATUS)"
fi

# 2. Test API Gateway Health
echo -n "[2/4] Checking API Gateway ($BASE_URL/api/v1/actuator/health)... "
GW_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/api/v1/actuator/health" || true)
if [ "$GW_STATUS" == "200" ]; then
  echo "PASS (HTTP 200)"
else
  echo "FAIL (HTTP $GW_STATUS)"
fi

# 3. Test Course Public API
echo -n "[3/4] Checking Course API ($BASE_URL/api/v1/courses)... "
COURSE_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/api/v1/courses" || true)
if [ "$COURSE_STATUS" == "200" ] || [ "$COURSE_STATUS" == "401" ]; then
  echo "PASS (HTTP $COURSE_STATUS - Route reachable)"
else
  echo "FAIL (HTTP $COURSE_STATUS)"
fi

# 4. Test Content Public API
echo -n "[4/4] Checking Content Service route... "
CONTENT_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/api/v1/content/health" || true)
echo "Status: HTTP $CONTENT_STATUS"

echo "============================================="
echo "Smoke test completed."
echo "============================================="
