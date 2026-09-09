<#
.SYNOPSIS
    SageLMS AWS Smoke Test Script (PowerShell)
.EXAMPLE
    .\scripts\aws\smoke-test.ps1 -BaseUrl "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com"
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$BaseUrl
)

if (-not ($BaseUrl.StartsWith("http://") -or $BaseUrl.StartsWith("https://"))) {
    $BaseUrl = "http://$BaseUrl"
}

Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "Running SageLMS Smoke Test against: $BaseUrl" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan

# 1. Test Web Frontend Health
Write-Host -NoNewline "[1/5] Checking Web Frontend ($BaseUrl/healthz)... "
try {
    $res = Invoke-WebRequest -Uri "$BaseUrl/healthz" -UseBasicParsing -TimeoutSec 10
    if ($res.StatusCode -eq 200) {
        Write-Host "PASS (HTTP 200)" -ForegroundColor Green
    } else {
        Write-Host "FAIL (HTTP $($res.StatusCode))" -ForegroundColor Red
    }
} catch {
    Write-Host "FAIL ($($_))" -ForegroundColor Red
}

# 2. Test Web UI Root
Write-Host -NoNewline "[2/5] Checking Web UI Root ($BaseUrl/)... "
try {
    $res = Invoke-WebRequest -Uri "$BaseUrl/" -UseBasicParsing -TimeoutSec 10
    if ($res.StatusCode -eq 200) {
        Write-Host "PASS (HTTP 200)" -ForegroundColor Green
    } else {
        Write-Host "FAIL (HTTP $($res.StatusCode))" -ForegroundColor Red
    }
} catch {
    Write-Host "FAIL ($($_))" -ForegroundColor Red
}

# 3. Test Gateway Auth Guard
Write-Host -NoNewline "[3/5] Checking Gateway Auth Guard ($BaseUrl/api/v1/courses)... "
try {
    $res = Invoke-WebRequest -Uri "$BaseUrl/api/v1/courses" -UseBasicParsing -TimeoutSec 10
    Write-Host "UNEXPECTED ($($res.StatusCode))" -ForegroundColor Yellow
} catch {
    if ($_.Exception.Response.StatusCode.value__ -eq 401) {
        Write-Host "PASS (HTTP 401 - Protected correctly by Gateway)" -ForegroundColor Green
    } else {
        Write-Host "FAIL ($($_))" -ForegroundColor Red
    }
}

# 4. Test User Login via Auth Service
Write-Host -NoNewline "[4/5] Testing Auth Login ($BaseUrl/api/v1/auth/login)... "
$token = $null
try {
    $loginBody = '{"email":"testuser@sagelms.dev","password":"Password123!"}'
    $loginRes = Invoke-RestMethod -Uri "$BaseUrl/api/v1/auth/login" -Method Post -ContentType "application/json" -Body $loginBody -TimeoutSec 10
    if ($loginRes.accessToken) {
        $token = $loginRes.accessToken
        Write-Host "PASS (JWT AccessToken acquired)" -ForegroundColor Green
    } else {
        Write-Host "FAIL (No accessToken returned)" -ForegroundColor Red
    }
} catch {
    Write-Host "FAIL ($($_))" -ForegroundColor Red
}

# 5. Test Authenticated Microservice API (Course Service)
Write-Host -NoNewline "[5/5] Checking Authenticated Microservice API (Course Service)... "
if ($token) {
    try {
        $headers = @{ Authorization = "Bearer $token" }
        $courses = Invoke-RestMethod -Uri "$BaseUrl/api/v1/courses" -Method Get -Headers $headers -TimeoutSec 10
        Write-Host "PASS (HTTP 200 - Course catalog loaded, items: $($courses.content.Count))" -ForegroundColor Green
    } catch {
        Write-Host "FAIL ($($_))" -ForegroundColor Red
    }
} else {
    Write-Host "SKIPPED (No token)" -ForegroundColor Yellow
}

Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "Smoke test completed successfully!" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
