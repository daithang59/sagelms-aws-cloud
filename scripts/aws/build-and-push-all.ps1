# ==============================================================================
# Script: build-and-push-all.ps1
# Description: Build and push all SageLMS Docker images to AWS ECR
# ==============================================================================
param (
    [string]$Region = "ap-southeast-1",
    [string]$Service = "all"
)

$ErrorActionPreference = "Stop"

Write-Host "==> Resolving AWS Account ID..." -ForegroundColor Cyan
$identity = aws sts get-caller-identity | ConvertFrom-Json
$accountId = $identity.Account
$ecrRegistry = "$accountId.dkr.ecr.$Region.amazonaws.com"
Write-Host "    Account ID: $accountId" -ForegroundColor Green
Write-Host "    ECR Registry: $ecrRegistry" -ForegroundColor Green

Write-Host "==> Logging in to Amazon ECR..." -ForegroundColor Cyan
aws ecr get-login-password --region $Region | docker login --username AWS --password-stdin $ecrRegistry
if ($LASTEXITCODE -ne 0) {
    Write-Error "ECR login failed!"
    exit 1
}

$services = @(
    @{ Name = "web"; Path = "apps/web"; Tag = "$ecrRegistry/sagelms/web:latest" },
    @{ Name = "gateway"; Path = "services/gateway"; Tag = "$ecrRegistry/sagelms/gateway:latest" },
    @{ Name = "auth-service"; Path = "services/auth-service"; Tag = "$ecrRegistry/sagelms/auth-service:latest" },
    @{ Name = "course-service"; Path = "services/course-service"; Tag = "$ecrRegistry/sagelms/course-service:latest" },
    @{ Name = "content-service"; Path = "services/content-service"; Tag = "$ecrRegistry/sagelms/content-service:latest" },
    @{ Name = "progress-service"; Path = "services/progress-service"; Tag = "$ecrRegistry/sagelms/progress-service:latest" },
    @{ Name = "assessment-service"; Path = "services/assessment-service"; Tag = "$ecrRegistry/sagelms/assessment-service:latest" },
    @{ Name = "challenge-service"; Path = "services/challenge-service"; Tag = "$ecrRegistry/sagelms/challenge-service:latest" },
    @{ Name = "ai-tutor-service"; Path = "services/ai-tutor-service"; Tag = "$ecrRegistry/sagelms/ai-tutor-service:latest" }
)

if ($Service -ne "all") {
    $services = $services | Where-Object { $_.Name -eq $Service }
    if ($services.Count -eq 0) {
        Write-Error "Service '$Service' not found in service list."
        exit 1
    }
}

foreach ($svc in $services) {
    Write-Host "`n------------------------------------------------------------" -ForegroundColor Yellow
    Write-Host "==> Processing $($svc.Name)..." -ForegroundColor Yellow
    Write-Host "    Directory: $($svc.Path)"
    Write-Host "    Target Image: $($svc.Tag)"
    Write-Host "------------------------------------------------------------" -ForegroundColor Yellow

    Write-Host "==> Building Docker image for $($svc.Name)..." -ForegroundColor Cyan
    docker build -t $($svc.Tag) -f "$($svc.Path)/Dockerfile" $($svc.Path)
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Docker build failed for $($svc.Name)!"
        exit 1
    }

    Write-Host "==> Pushing image to ECR: $($svc.Tag)..." -ForegroundColor Cyan
    docker push $($svc.Tag)
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Docker push failed for $($svc.Name)!"
        exit 1
    }

    Write-Host "==> Successfully pushed $($svc.Name) to ECR." -ForegroundColor Green
}

Write-Host "`n============================================================" -ForegroundColor Green
Write-Host "==> All requested services have been built and pushed to ECR!" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
