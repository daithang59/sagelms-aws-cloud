<#
.SYNOPSIS
    SageLMS AWS Cloud - Script Bật/Tắt Tài Nguyên Để Tiết Kiệm Chi Phí (Cost Control)
.DESCRIPTION
    Cho phép tạm dừng (Stop / Scale to 0) và bật lại (Start / Scale to 1) các tài nguyên
    tính phí theo giờ trên AWS (ECS Fargate Containers + Amazon RDS PostgreSQL).
.PARAMETER Action
    Chức năng thực thi: 'stop', 'start', hoặc 'status'.
.PARAMETER ClusterName
    Tên ECS Cluster (mặc định: 'sagelms-dev-ecs').
.PARAMETER DbIdentifier
    Tên RDS PostgreSQL Instance (mặc định: 'sagelms-dev-rds').
.PARAMETER Region
    Khu vực AWS (mặc định: 'ap-southeast-1').
.EXAMPLE
    .\scripts\aws\manage-cost.ps1 -Action status
    .\scripts\aws\manage-cost.ps1 -Action stop
    .\scripts\aws\manage-cost.ps1 -Action start
#>
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("stop", "start", "status")]
    [string]$Action,

    [string]$ClusterName = "sagelms-dev-ecs",
    [string]$DbIdentifier = "sagelms-dev-rds",
    [string]$Region = "ap-southeast-1"
)

$services = @(
    "web",
    "gateway",
    "auth-service",
    "course-service",
    "content-service",
    "progress-service",
    "assessment-service",
    "challenge-service",
    "ai-tutor-service"
)

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "SageLMS AWS Cost Control Tool" -ForegroundColor Cyan
Write-Host "Action:  $($Action.ToUpper())" -ForegroundColor Yellow
Write-Host "Cluster: $ClusterName | Region: $Region" -ForegroundColor DarkGray
Write-Host "==========================================================" -ForegroundColor Cyan

# -----------------------------------------------------------------------------
# Function: Check Current Status
# -----------------------------------------------------------------------------
function Show-Status {
    Write-Host "`n[1/2] Kiểm tra trạng thái Database RDS ($DbIdentifier)..." -ForegroundColor Cyan
    try {
        $dbStatus = aws rds describe-db-instances --db-instance-identifier $DbIdentifier `
            --region $Region --query "DBInstances[0].DBInstanceStatus" --output text
        $dbClass  = aws rds describe-db-instances --db-instance-identifier $DbIdentifier `
            --region $Region --query "DBInstances[0].DBInstanceClass" --output text
        
        $color = if ($dbStatus -eq "available") { "Green" } elseif ($dbStatus -eq "stopped") { "Yellow" } else { "Magenta" }
        Write-Host "  -> RDS PostgreSQL: $dbStatus ($dbClass)" -ForegroundColor $color
    } catch {
        Write-Host "  -> Không thể lấy trạng thái RDS: $_" -ForegroundColor Red
    }

    Write-Host "`n[2/2] Kiểm tra trạng thái 9 Microservices trên ECS ($ClusterName)..." -ForegroundColor Cyan
    try {
        $svcData = aws ecs describe-services --cluster $ClusterName --services $services `
            --region $Region --query "services[*].{Name:serviceName,Running:runningCount,Desired:desiredCount,Status:status}" `
            --output json | ConvertFrom-Json

        $svcData | Format-Table -Property @(
            @{Label="Service Name"; Expression={$_.Name}},
            @{Label="Running Tasks"; Expression={$_.Running}},
            @{Label="Desired Tasks"; Expression={$_.Desired}},
            @{Label="Service Status"; Expression={$_.Status}}
        )
    } catch {
        Write-Host "  -> Không thể lấy trạng thái ECS Services: $_" -ForegroundColor Red
    }
}

# -----------------------------------------------------------------------------
# Action: STATUS
# -----------------------------------------------------------------------------
if ($Action -eq "status") {
    Show-Status
    exit 0
}

# -----------------------------------------------------------------------------
# Action: STOP (Scale ECS to 0, Stop RDS)
# -----------------------------------------------------------------------------
if ($Action -eq "stop") {
    Write-Host "`n>>> Đang thực hiện TẠM DỪNG các tài nguyên để tiết kiệm chi phí..." -ForegroundColor Yellow

    # 1. Scale 9 ECS Services to 0
    Write-Host "`n[Bước 1/2] Đang scale 9 ECS services về 0 tasks..." -ForegroundColor Cyan
    foreach ($svc in $services) {
        Write-Host -NoNewline "  -> Scaling $svc -> desired-count: 0 ... "
        $null = aws ecs update-service --cluster $ClusterName --service $svc --desired-count 0 --region $Region
        Write-Host "OK" -ForegroundColor Green
    }

    # 2. Stop RDS Instance
    Write-Host "`n[Bước 2/2] Đang dừng Amazon RDS PostgreSQL ($DbIdentifier)..." -ForegroundColor Cyan
    try {
        $dbStatus = aws rds describe-db-instances --db-instance-identifier $DbIdentifier `
            --region $Region --query "DBInstances[0].DBInstanceStatus" --output text
        
        if ($dbStatus -eq "available") {
            $null = aws rds stop-db-instance --db-instance-identifier $DbIdentifier --region $Region
            Write-Host "  -> Lệnh Stop RDS đã gửi thành công! (RDS chuyển sang trạng thái: stopping)" -ForegroundColor Green
        } elseif ($dbStatus -eq "stopped") {
            Write-Host "  -> RDS đã ở trạng thái STOPPED từ trước." -ForegroundColor Yellow
        } else {
            Write-Host "  -> RDS đang ở trạng thái '$dbStatus', không thể gửi lệnh stop lúc này." -ForegroundColor Magenta
        }
    } catch {
        Write-Host "  -> Lỗi khi dừng RDS: $_" -ForegroundColor Red
    }

    Write-Host "`n==========================================================" -ForegroundColor Green
    Write-Host "TẤT CẢ TÀI NGUYÊN COMPUTE ĐÃ ĐƯỢC TẠM DỪNG THÀNH CÔNG!" -ForegroundColor Green
    Write-Host "- 9 ECS Fargate tasks đang giảm dần về 0 (Chi phí Compute Fargate = `$0)." -ForegroundColor White
    Write-Host "- RDS PostgreSQL đang dừng (Chỉ tốn phí lưu trữ ổ đĩa gp3 ~`$2.3/tháng, phí Compute = `$0)." -ForegroundColor White
    Write-Host "Lưu ý: ALB, NAT Gateway và ElastiCache vẫn giữ nguyên kết nối để bật lại tức thì." -ForegroundColor DarkGray
    Write-Host "==========================================================" -ForegroundColor Green
}

# -----------------------------------------------------------------------------
# Action: START (Start RDS, Wait available, Scale ECS to 1)
# -----------------------------------------------------------------------------
if ($Action -eq "start") {
    Write-Host "`n>>> Đang thực hiện KHỞI ĐỘNG LẠI toàn bộ hệ thống SageLMS..." -ForegroundColor Cyan

    # 1. Start RDS Instance
    Write-Host "`n[Bước 1/2] Đang kiểm tra và khởi động Amazon RDS PostgreSQL ($DbIdentifier)..." -ForegroundColor Cyan
    $dbStatus = aws rds describe-db-instances --db-instance-identifier $DbIdentifier `
        --region $Region --query "DBInstances[0].DBInstanceStatus" --output text
    
    if ($dbStatus -eq "stopped") {
        Write-Host "  -> Gửi lệnh Start RDS..." -ForegroundColor Yellow
        $null = aws rds start-db-instance --db-instance-identifier $DbIdentifier --region $Region
        Write-Host "  -> Đang chờ RDS PostgreSQL sẵn sàng (quá trình này mất khoảng 1-2 phút)..." -ForegroundColor Yellow
        aws rds wait db-instance-available --db-instance-identifier $DbIdentifier --region $Region
        Write-Host "  -> RDS PostgreSQL đã SẴN SÀNG (available)!" -ForegroundColor Green
    } elseif ($dbStatus -eq "available") {
        Write-Host "  -> RDS PostgreSQL đã sẵn sàng từ trước!" -ForegroundColor Green
    } else {
        Write-Host "  -> RDS đang ở trạng thái '$dbStatus'. Chờ hoàn tất..." -ForegroundColor Yellow
        aws rds wait db-instance-available --db-instance-identifier $DbIdentifier --region $Region
        Write-Host "  -> RDS PostgreSQL đã SẴN SÀNG (available)!" -ForegroundColor Green
    }

    # 2. Scale 9 ECS Services to 1
    Write-Host "`n[Bước 2/2] Đang scale 9 ECS services lên 1 task..." -ForegroundColor Cyan
    foreach ($svc in $services) {
        Write-Host -NoNewline "  -> Scaling $svc -> desired-count: 1 ... "
        $null = aws ecs update-service --cluster $ClusterName --service $svc --desired-count 1 --region $Region
        Write-Host "OK" -ForegroundColor Green
    }

    Write-Host "`n==========================================================" -ForegroundColor Green
    Write-Host "HỆ THỐNG SAGELMS ĐÃ ĐƯỢC KHỞI ĐỘNG THÀNH CÔNG!" -ForegroundColor Green
    Write-Host "- RDS PostgreSQL: Available" -ForegroundColor White
    Write-Host "- 9 ECS Fargate tasks đang tự động kéo image và khởi chạy." -ForegroundColor White
    Write-Host "- Sau 1-2 phút, bạn có thể kiểm tra Web UI tại:" -ForegroundColor White
    Write-Host "  http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com" -ForegroundColor Cyan
    Write-Host "==========================================================" -ForegroundColor Green
}
