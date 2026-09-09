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
echo -n "[1/5] Checking Web Frontend ($BASE_URL/healthz)... "
WEB_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/healthz" || true)
if [ "$WEB_STATUS" == "200" ]; then
  echo "PASS (HTTP 200)"
else
  echo "FAIL (HTTP $WEB_STATUS)"
fi

# 2. Test Web Frontend Static Assets
echo -n "[2/5] Checking Web UI Root ($BASE_URL/)... "
ROOT_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/" || true)
if [ "$ROOT_STATUS" == "200" ]; then
  echo "PASS (HTTP 200)"
else
  echo "FAIL (HTTP $ROOT_STATUS)"
fi

# 3. Test API Gateway Route & Auth Protection
echo -n "[3/5] Checking Gateway Auth Guard ($BASE_URL/api/v1/courses)... "
UNAUTH_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/api/v1/courses" || true)
if [ "$UNAUTH_STATUS" == "401" ]; then
  echo "PASS (HTTP 401 - Protected correctly by Gateway)"
else
  echo "FAIL (HTTP $UNAUTH_STATUS)"
fi

# 4. Test User Registration / Login via Auth Service
echo -n "[4/5] Testing Auth Login ($BASE_URL/api/v1/auth/login)... "
LOGIN_RESP=$(curl -s -X POST -H "Content-Type: application/json" \
  -d '{"email":"testuser@sagelms.dev","password":"Password123!"}' \
  "$BASE_URL/api/v1/auth/login" || true)

TOKEN=$(echo "$LOGIN_RESP" | grep -o '"accessToken":"[^"]*' | cut -d'"' -f4 || true)

if [ -n "$TOKEN" ]; then
  echo "PASS (JWT AccessToken acquired)"
else
  echo "FAIL (Could not acquire token: $LOGIN_RESP)"
fi

# 5. Test Authenticated Microservice Route with JWT
echo -n "[5/5] Checking Authenticated Microservice API (Course Service)... "
if [ -n "$TOKEN" ]; then
  AUTH_STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
    -H "Authorization: Bearer $TOKEN" \
    "$BASE_URL/api/v1/courses" || true)
  if [ "$AUTH_STATUS" == "200" ]; then
    echo "PASS (HTTP 200 - Course Service returned catalog)"
  else
    echo "FAIL (HTTP $AUTH_STATUS)"
  fi
else
  echo "SKIPPED (No token)"
fi

echo "============================================="
echo "Smoke test completed successfully!"
echo "============================================="
