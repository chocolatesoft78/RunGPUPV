param(
    [switch]$Elevated
)

# ============================================================
# 2026 GeForce GPU / Hyper-V 환경 점검 및 가상화 설정 v3.0
# 설계: 송과체 최주호
# 검수 및 테스트: 송지동 이지동
# 목적: PC별 환경 확인, 최소 50% / 최적 70% / 최대 90% 배분, 가용 VRAM 80% 및 장치 최대 논리 영역 자동 산출
# ============================================================

function Invoke-SelfElevation {
    $exePath = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    $argList = @()

    if (-not [string]::IsNullOrWhiteSpace($PSCommandPath) -and ($exePath -notlike "*powershell.exe" -and $exePath -notlike "*pwsh.exe")) {
        $argList += "-Elevated"
    } elseif (-not [string]::IsNullOrWhiteSpace($PSCommandPath)) {
        $argList += "-NoProfile"
        $argList += "-ExecutionPolicy"
        $argList += "Bypass"
        $argList += "-File"
        $argList += "`"$PSCommandPath`""
        $argList += "-Elevated"
    } else {
        $argList += "-Elevated"
    }

    try {
        Start-Process -FilePath $exePath -ArgumentList $argList -Verb RunAs -ErrorAction Stop | Out-Null
        exit 0
    } catch {
        Write-Warning "UAC 관리자 권한 상승이 취소되었거나 실패했습니다: $($_.Exception.Message)"
        $null = Read-Host "아무 키나 누르거나 Enter를 눌러 종료하세요"
        exit 1
    }
}

if (-not $Elevated) {
    Clear-Host
    Write-Host "============================================================" -ForegroundColor Yellow
    Write-Host " [사전 경고 및 프로그램 성격 안내]" -ForegroundColor Yellow
    Write-Host "============================================================" -ForegroundColor Yellow
    Write-Host "본 프로그램은 현재 PC의 Windows/CPU/RAM/GPU 정보와 Hyper-V 상태,"
    Write-Host "GPU 파티셔닝 지원 여부 및 물리 VRAM을 점검하고, 설정값에 따라"
    Write-Host "가상화 배분 비율(최소 50% / 최적 70% / 최대 90%), 가용 VRAM(80%)"
    Write-Host "및 장치 최대 논리 영역 기준을 확인·적용하기 위한 유틸리티입니다."
    Write-Host ""
    Write-Host "- 동의 시 Windows 사용자 계정 컨트롤(UAC) 관리자 권한 상승 창이 표시됩니다."
    Write-Host "- 설정 변경 옵션 활성 시 부팅 구성(bcdedit) 또는 Hyper-V VM 설정이 변경될 수 있습니다."
    Write-Host "- 원치 않으시면 지금 종료해 주세요."
    Write-Host "============================================================" -ForegroundColor Yellow
    Write-Host ""

    $consent = Read-Host "위 내용을 확인하고 관리자 권한으로 실행하는 데 동의하십니까? [I agree / Yes]"
    $normalizedConsent = ($consent -as [string]).Trim().ToLower()

    if ($normalizedConsent -notin @("i agree", "yes")) {
        Write-Host ""
        Write-Host "동의하지 않으므로 프로그램을 종료합니다." -ForegroundColor Red
        Start-Sleep -Seconds 1
        exit 0
    }

    $currentIdentity  = [Security.Principal.WindowsIdentity]::GetCurrent()
    $currentPrincipal = New-Object Security.Principal.WindowsPrincipal($currentIdentity)
    $alreadyAdmin     = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    if (-not $alreadyAdmin) {
        Write-Host ""
        Write-Host "동의를 확인했습니다. UAC 관리자 권한 상승을 요청합니다..." -ForegroundColor Green
        Invoke-SelfElevation
    }
}

# [설정]
$EnableHypervisorAuto   = $false
$ApplyToAdapters        = $false
$ApplyLogicalProcessors = $false

# 가상화 배분 비율 설정 (최소 50% / 최적 70% / 최대 90%)
$GPU_Min_Percentage     = 50
$GPU_Optimal_Percentage = 70
$GPU_Max_Percentage     = 90
$GPU_TotalResource      = 1000000000

# 장치 파티션 조회 실패 시에만 사용할 폴백 값 (기본 32, 고정값이 아님)
$FallbackPartitionCount = 32

# GPU VRAM 설정 (최대 가용 물리 VRAM의 80% 사용, 조회 실패 시 폴백 GB)
$VRAM_Allocation_Ratio = 0.80
$FallbackVRAM_GB       = 8

Write-Host "`n===== 1. 관리자 권한 확인 =====" -ForegroundColor Cyan

$identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if ($isAdmin) {
    Write-Host "관리자 권한: 확인"
} else {
    Write-Warning "관리자 권한이 없습니다. 일부 기능은 건너뜁니다."
}

Write-Host "`n===== 2. Windows 및 CPU / RAM 확인 =====" -ForegroundColor Cyan

$osInfo  = Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber
$cpuInfo = Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors
$ramInfo = Get-CimInstance Win32_ComputerSystem | Select-Object @{
    Name = "RAM_GB"
    Expression = { [math]::Round($_.TotalPhysicalMemory / 1GB, 2) }
}

Write-Host ($osInfo | Format-Table -AutoSize | Out-String).Trim()
Write-Host ($cpuInfo | Format-Table -AutoSize | Out-String).Trim()
Write-Host ($ramInfo | Format-Table -AutoSize | Out-String).Trim()

Write-Host "`n===== 3. GPU 확인 =====" -ForegroundColor Cyan

$rawGpus = @(Get-CimInstance Win32_VideoController)
$gpuInfo = $rawGpus | Select-Object Name, DriverVersion, @{
    Name = "AdapterRAM_GB_WMI"
    Expression = {
        $ramVal = [uint64]($_.AdapterRAM)
        if ($ramVal -gt 0) { [math]::Round($ramVal / 1GB, 2) } else { 0 }
    }
}
Write-Host ($gpuInfo | Format-Table -AutoSize | Out-String).Trim()

Write-Host "`n===== 4. Hypervisor 부팅 설정 =====" -ForegroundColor Cyan

$bcdeditPath = "$env:SystemRoot\Sysnative\bcdedit.exe"
if (-not (Test-Path $bcdeditPath)) {
    $bcdeditPath = "$env:SystemRoot\System32\bcdedit.exe"
}

if (-not (Test-Path $bcdeditPath)) {
    Write-Warning "bcdedit.exe를 찾을 수 없습니다."
} elseif ($EnableHypervisorAuto) {
    if ($isAdmin) {
        & $bcdeditPath /set hypervisorlaunchtype auto
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Hypervisor 자동 부팅 설정 완료. 재부팅 필요."
        } else {
            Write-Warning "부팅 설정 변경 실패."
        }
    } else {
        Write-Warning "관리자 권한이 없어 부팅 설정을 변경하지 않았습니다."
    }
} else {
    Write-Host "조회 모드: 부팅 설정을 변경하지 않습니다."
    & $bcdeditPath /enum '{current}'
}

Write-Host "`n===== 5. Hyper-V 기능 및 VM 상태 확인 (Get-VM) =====" -ForegroundColor Cyan

$hyperVModule = Get-Module -ListAvailable -Name Hyper-V
$vms = @()

if (-not $hyperVModule) {
    Write-Warning "Hyper-V PowerShell 모듈이 없습니다. VM 관련 점검을 건너뜁니다."
} else {
    try {
        Import-Module Hyper-V -ErrorAction Stop
        Write-Host "Hyper-V 모듈 로드 성공."
    } catch {
        Write-Warning "Hyper-V 모듈 로드 실패: $($_.Exception.Message)"
    }
}

if (Get-Command Get-VM -ErrorAction SilentlyContinue) {
    try {
        $vms = @(Get-VM -ErrorAction Stop)
        if ($vms.Count -eq 0) {
            Write-Host "등록된 VM이 없습니다."
        } else {
            $vmView = $vms | Select-Object Name, State, ProcessorCount, MemoryAssigned
            Write-Host ($vmView | Format-Table -AutoSize | Out-String).Trim()
        }
    } catch {
        Write-Warning "VM 상태 확인 실패: $($_.Exception.Message)"
        $vms = @()
    }
} else {
    Write-Warning "Get-VM 명령어를 사용할 수 없습니다."
}

Write-Host "`n===== 6. GPU 파티셔닝 지원(장치 최대치 검사) 및 물리 VRAM 확인 =====" -ForegroundColor Cyan

$gpus = @()
$deviceMaxList = @()
$detectedMaxPartitionCount = 0
$partitionSource = "Fallback"
$detectedPhysicalVRAM_Bytes = [uint64]0
$vramSource = "Fallback"

if (Get-Command Get-VMHostPartitionableGpu -ErrorAction SilentlyContinue) {
    try {
        $gpus = @(Get-VMHostPartitionableGpu -ErrorAction Stop)
        if ($gpus.Count -gt 0) {
            foreach ($g in $gpus) {
                $devMax = 0
                if ($null -ne $g.ValidPartitionCounts) {
                    $nums = @($g.ValidPartitionCounts | ForEach-Object {
                        if ($_ -match '^\d+$') { [int]$_ }
                    })
                    if ($nums.Count -gt 0) {
                        $devMax = ($nums | Measure-Object -Maximum).Maximum
                    }
                }
                if ($devMax -le 0 -and $null -ne $g.PartitionCount -and "$($g.PartitionCount)" -match '^\d+$') {
                    $devMax = [int]$g.PartitionCount
                }

                $deviceMaxList += [PSCustomObject]@{
                    Name            = $g.Name
                    MaxPartition    = $devMax
                    CurrentPartition = $g.PartitionCount
                    ValidCounts     = ($g.ValidPartitionCounts -join ",")
                }

                if ($devMax -gt $detectedMaxPartitionCount) {
                    $detectedMaxPartitionCount = $devMax
                    $partitionSource = "Get-VMHostPartitionableGpu ($($g.Name))"
                }
            }

            Write-Host ($deviceMaxList | Format-Table -AutoSize | Out-String).Trim()
        } else {
            Write-Warning "GPU 파티셔닝 가능 장치가 보고되지 않았습니다."
        }
    } catch {
        Write-Warning "GPU 파티셔닝 조회 실패: $($_.Exception.Message)"
    }
} else {
    Write-Warning "GPU 파티셔닝 조회 명령어가 없습니다."
}

if ($detectedMaxPartitionCount -gt 0) {
    $TargetLogicalArea = [int]$detectedMaxPartitionCount
    Write-Host "감지된 장치 최대 논리 영역/파티션 수: $TargetLogicalArea (출처: $partitionSource)" -ForegroundColor Green
} else {
    $TargetLogicalArea = [int]$FallbackPartitionCount
    Write-Warning "장치 파티션 최대치를 자동 감지하지 못해 폴백 값($TargetLogicalArea)을 사용합니다."
}

$nvidiaSmiCmd = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if (-not $nvidiaSmiCmd) {
    $defaultSmi = "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe"
    if (Test-Path $defaultSmi) {
        $nvidiaSmiCmd = Get-Item $defaultSmi
    }
}

if ($nvidiaSmiCmd) {
    try {
        $smiLines = & $nvidiaSmiCmd.Source --query-gpu=memory.total --format=csv,noheader,nounits 2>$null
        if ($LASTEXITCODE -eq 0 -and $smiLines) {
            foreach ($line in $smiLines) {
                $trimmed = ($line -as [string]).Trim()
                if ($trimmed -match '^\d+(\.\d+)?$') {
                    $mib = [double]$trimmed
                    $bytesFromSmi = [uint64][math]::Round($mib * 1MB)
                    if ($bytesFromSmi -gt $detectedPhysicalVRAM_Bytes) {
                        $detectedPhysicalVRAM_Bytes = $bytesFromSmi
                        $vramSource = "nvidia-smi (memory.total)"
                    }
                }
            }
        }
    } catch {
        Write-Warning "nvidia-smi VRAM 조회 실패: $($_.Exception.Message)"
    }
}

if ($detectedPhysicalVRAM_Bytes -eq 0) {
    try {
        $regPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*"
        $regItems = Get-ItemProperty -Path $regPath -Name "HardwareInformation.qwMemorySize" -ErrorAction SilentlyContinue
        foreach ($item in $regItems) {
            $qwVal = $item."HardwareInformation.qwMemorySize"
            if ($null -ne $qwVal) {
                $bytesFromReg = [uint64]$qwVal
                if ($bytesFromReg -gt $detectedPhysicalVRAM_Bytes) {
                    $detectedPhysicalVRAM_Bytes = $bytesFromReg
                    $vramSource = "Registry (qwMemorySize)"
                }
            }
        }
    } catch {
        Write-Warning "레지스트리 qwMemorySize 조회 실패: $($_.Exception.Message)"
    }
}

if ($detectedPhysicalVRAM_Bytes -eq 0 -and $rawGpus.Count -gt 0) {
    $maxAdapterRam = ($rawGpus | ForEach-Object { [uint64]($_.AdapterRAM) } | Measure-Object -Maximum).Maximum
    if ($maxAdapterRam -gt 0) {
        $detectedPhysicalVRAM_Bytes = [uint64]$maxAdapterRam
        $vramSource = "Win32_VideoController (AdapterRAM - 4GB cap 주의)"
    }
}

if ($detectedPhysicalVRAM_Bytes -gt 0) {
    $VRAM_Bytes = [uint64][math]::Round($detectedPhysicalVRAM_Bytes * $VRAM_Allocation_Ratio)
    $GPU_VRAM_GB = [math]::Round($VRAM_Bytes / 1GB, 2)
    $physVRAM_GB = [math]::Round($detectedPhysicalVRAM_Bytes / 1GB, 2)
    Write-Host "감지된 최대 물리 VRAM: ${physVRAM_GB} GB (출처: $vramSource)" -ForegroundColor Green
    Write-Host "적용 대상 VRAM ($([int]($VRAM_Allocation_Ratio * 100))%): ${GPU_VRAM_GB} GB ($VRAM_Bytes Bytes)" -ForegroundColor Green
} else {
    $VRAM_Bytes = [uint64]([math]::Round(($FallbackVRAM_GB * 1GB) * $VRAM_Allocation_Ratio))
    $GPU_VRAM_GB = [math]::Round($VRAM_Bytes / 1GB, 2)
    Write-Warning "물리 VRAM을 자동 감지하지 못해 폴백 ${FallbackVRAM_GB}GB의 $([int]($VRAM_Allocation_Ratio * 100))% (${GPU_VRAM_GB}GB)로 설정합니다."
}

Write-Host "`n===== 7. 가상화 설정 적용 및 결과 표 출력 (최소 50% / 최적 70% / 최대 90%, VRAM ${GPU_VRAM_GB}GB [80%], 장치 최대 논리 영역 ${TargetLogicalArea}) =====" -ForegroundColor Cyan

$MinResource     = [math]::Round($GPU_TotalResource * $GPU_Min_Percentage / 100)
$OptimalResource = [math]::Round($GPU_TotalResource * $GPU_Optimal_Percentage / 100)
$MaxResource     = [math]::Round($GPU_TotalResource * $GPU_Max_Percentage / 100)

$appliedCount = 0
if ($ApplyToAdapters -and ($vms.Count -gt 0) -and (Get-Command Set-VMGpuPartitionAdapter -ErrorAction SilentlyContinue)) {
    foreach ($vm in $vms) {
        try {
            if ($vm.State -ne 'Off') {
                Write-Warning "$($vm.Name): GPU 파티션 어댑터 변경을 위해서는 VM이 'Off' 상태여야 합니다. (현재 상태: $($vm.State))"
                continue
            }

            Get-VMGpuPartitionAdapter -VMName $vm.Name -ErrorAction Stop | Set-VMGpuPartitionAdapter `
                -MinPartitionCompute $MinResource `
                -OptimalPartitionCompute $OptimalResource `
                -MaxPartitionCompute $MaxResource `
                -MinPartitionEncode $MinResource `
                -OptimalPartitionEncode $OptimalResource `
                -MaxPartitionEncode $MaxResource `
                -MinPartitionDecode $MinResource `
                -OptimalPartitionDecode $OptimalResource `
                -MaxPartitionDecode $MaxResource `
                -MinPartitionVRAM $VRAM_Bytes `
                -OptimalPartitionVRAM $VRAM_Bytes `
                -MaxPartitionVRAM $VRAM_Bytes

            $appliedCount++
        } catch {
            Write-Warning "$($vm.Name): GPU 파티션 어댑터 적용 실패 - $($_.Exception.Message)"
        }
    }
}

$logicalAppliedCount = 0
if ($ApplyLogicalProcessors -and ($vms.Count -gt 0) -and (Get-Command Set-VMProcessor -ErrorAction SilentlyContinue)) {
    foreach ($vm in $vms) {
        try {
            if ($vm.State -ne 'Off') {
                Write-Warning "$($vm.Name): 논리 프로세서($TargetLogicalArea) 변경을 위해서는 VM이 'Off' 상태여야 합니다. (현재 상태: $($vm.State))"
                continue
            }

            Set-VMProcessor -VMName $vm.Name -Count $TargetLogicalArea -ErrorAction Stop
            $logicalAppliedCount++
        } catch {
            Write-Warning "$($vm.Name): 논리 프로세서($TargetLogicalArea) 적용 실패 - $($_.Exception.Message)"
        }
    }
}

$statusText = if ($ApplyToAdapters -and $appliedCount -gt 0) {
    "Applied ($appliedCount VM)"
} elseif ($ApplyToAdapters) {
    "No Target VM/Adapter"
} else {
    "Calc/Check Only"
}

$logicalStatusText = if ($ApplyLogicalProcessors -and $logicalAppliedCount -gt 0) {
    "Applied ($logicalAppliedCount VM)"
} elseif ($ApplyLogicalProcessors) {
    "No Target VM"
} else {
    "Auto-Detected ($TargetLogicalArea)"
}

$vmStatusText = if ($vms.Count -gt 0) { "VM Found" } else { "No VM" }

$summaryTable = @(
    [PSCustomObject]@{
        Profile    = "Min (최소)"
        Percent    = "$GPU_Min_Percentage%"
        Allocation = $MinResource
        VRAM       = "$GPU_VRAM_GB GB ($VRAM_Bytes B)"
        Status     = $statusText
    }
    [PSCustomObject]@{
        Profile    = "Optimal (최적)"
        Percent    = "$GPU_Optimal_Percentage%"
        Allocation = $OptimalResource
        VRAM       = "$GPU_VRAM_GB GB ($VRAM_Bytes B)"
        Status     = $statusText
    }
    [PSCustomObject]@{
        Profile    = "Max (최대)"
        Percent    = "$GPU_Max_Percentage%"
        Allocation = $MaxResource
        VRAM       = "$GPU_VRAM_GB GB ($VRAM_Bytes B)"
        Status     = $statusText
    }
    [PSCustomObject]@{
        Profile    = "VRAM Target (80%)"
        Percent    = "80%"
        Allocation = $VRAM_Bytes
        VRAM       = "$GPU_VRAM_GB GB"
        Status     = $statusText
    }
    [PSCustomObject]@{
        Profile    = "Device Max Logic (장치 최대)"
        Percent    = "-"
        Allocation = $TargetLogicalArea
        VRAM       = "-"
        Status     = $logicalStatusText
    }
    [PSCustomObject]@{
        Profile    = "Registered VMs"
        Percent    = "-"
        Allocation = $vms.Count
        VRAM       = "-"
        Status     = $vmStatusText
    }
)

Write-Host ($summaryTable | Format-Table -AutoSize | Out-String).Trim()

Write-Host "`n===== 점검 완료 =====" -ForegroundColor Green
Write-Host ""

try {
    if ($host.Name -eq 'ConsoleHost' -and -not [Console]::IsInputRedirected) {
        while ($host.UI.RawUI.KeyAvailable) {
            $null = $host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
        }
        Write-Host "아무키나 누르시면 종료합니다." -ForegroundColor Yellow
        $null = $host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    } else {
        $null = Read-Host "아무키나 누르시면 종료합니다."
    }
} catch {
    $null = Read-Host "아무키나 누르시면 종료합니다."
}
