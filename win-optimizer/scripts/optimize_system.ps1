# optimize_system.ps1 - Windows Optimizer Execution Module
# Applies optimizations: Privacy, Telemetry, Bloatware, Performance, GPU Shaders, DISM, SSD TRIM, and Dev Caches

param (
    [switch]$All,
    [switch]$Privacy,
    [switch]$Telemetry,
    [switch]$Bloatware,
    [switch]$Performance,
    [switch]$CleanTemp,
    [switch]$CleanUpdateCache,
    [switch]$CleanShaders,
    [switch]$CleanDev,
    [switch]$CleanAppCaches,
    [switch]$TrimSSD,
    [switch]$HealthCheck
)

# Import PathManager for unified paths
. "$PSScriptRoot\PathManager.ps1"

$ErrorActionPreference = "Continue"

# Initialize directories at start
Initialize-WinOptimizerDirs
$paths = Get-WinOptimizerPaths

$script:TotalReclaimedMB = 0

function Write-OptimizationLog {
    param([string]$Message, [string]$Type = "Info")
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $logEntry = "[$timestamp] [$Type] $Message"
    
    Add-Content -Path $paths.OptimizationLog -Value $logEntry
    
    $color = switch ($Type) {
        "Success" { "Green" }
        "Warning" { "Yellow" }
        "Error"   { "Red" }
        default   { "White" }
    }
    Write-Host $Message -ForegroundColor $color
}

function Set-RegistryValue {
    param(
        [string]$Path,
        [string]$Name,
        $Value,
        [string]$Type = "DWord"
    )
    
    try {
        if (!(Test-Path $Path)) {
            New-Item -Path $Path -Force | Out-Null
            Write-OptimizationLog "Created registry path: $Path" "Info"
        }
        Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force
        Write-OptimizationLog "Set $Path\$Name = $Value" "Success"
        return $true
    } catch {
        Write-OptimizationLog "Failed to set $Path\$Name : $($_.Exception.Message)" "Error"
        return $false
    }
}

function Disable-Telemetry {
    Write-Host "`n=== Disabling Telemetry ===" -ForegroundColor Cyan
    
    # 1. AllowTelemetry
    [void](Set-RegistryValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" -Name "AllowTelemetry" -Value 0)
    
    # 2. DiagTrack Service
    try {
        $diagTrack = Get-Service -Name "DiagTrack" -ErrorAction SilentlyContinue
        if ($diagTrack) {
            Stop-Service -Name "DiagTrack" -Force -ErrorAction SilentlyContinue
            Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\DiagTrack" -Name "Start" -Value 4 -ErrorAction SilentlyContinue
            Write-OptimizationLog "DiagTrack service stopped and disabled" "Success"
        }
    } catch {
        Write-OptimizationLog "Could not modify DiagTrack service" "Warning"
    }
    
    # 3. Feedback Hub
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy" -Name "FeedbackProductImprovementConfig" -Value 0)
    
    # 4. Handwriting data collection
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy" -Name "TailoredExperiencesWithDiagnosticDataEnabled" -Value 0)
    
    # 5. Activity History
    [void](Set-RegistryValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" -Name "EnableActivityFeed" -Value 0)
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy" -Name "PublishUserActivities" -Value 0)
}

function Disable-PrivacyAnnoyances {
    Write-Host "`n=== Disabling Privacy Annoyances ===" -ForegroundColor Cyan
    
    # 1. Advertising ID
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo" -Name "Enabled" -Value 0)
    
    # 2. Tailored Experiences
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy" -Name "TailoredExperiencesWithDiagnosticDataEnabled" -Value 0)
    
    # 3. Bing Search Suggestions
    [void](Set-RegistryValue -Path "HKCU:\Software\Policies\Microsoft\Windows\Explorer" -Name "DisableSearchBoxSuggestions" -Value 1)
    
    # 4. SCOOBE (Finish Setup Nudge)
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement" -Name "ScoobeSystemSettingEnabled" -Value 0)
    
    # 5. Start Menu Suggested Content
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" -Name "SubscribedContent-338387Enabled" -Value 0)
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" -Name "SubscribedContent-314559Enabled" -Value 0)
    
    # 6. Cloud Experience
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudExperienceHost\State" -Name "AccountsClientToken" -Value 0)
    
    # 7. Background Apps
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" -Name "GlobalUserDisabled" -Value 1)
}

function Disable-Bloatware {
    Write-Host "`n=== Disabling Bloatware ===" -ForegroundColor Cyan
    
    # 1. Delivery Optimization
    [void](Set-RegistryValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" -Name "DODownloadMode" -Value 0)
    [void](Set-RegistryValue -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config" -Name "DODownloadMode" -Value 0)
    
    # 2. Windows Spotlight
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" -Name "RotatingLockScreenEnabled" -Value 0)
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" -Name "RotatingLockScreenOverlayEnabled" -Value 0)
    
    # 3. Tips and Suggestions
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" -Name "SoftLandingEnabled" -Value 0)
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" -Name "PreviewEnabled" -Value 0)
    
    # 4. Edge Startup Boost & Background Mode
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Edge\Main" -Name "StartupBoostEnabled" -Value 0)
    [void](Set-RegistryValue -Path "HKCU:\Software\Microsoft\Edge\Main" -Name "BackgroundModeEnabled" -Value 0)
    
    # 5. OneDrive Startup Shortcut (if present)
    $oneDrivePath = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup"
    if (Test-Path "$oneDrivePath\OneDrive.lnk") {
        Remove-Item "$oneDrivePath\OneDrive.lnk" -Force -ErrorAction SilentlyContinue
        Write-OptimizationLog "Removed OneDrive startup shortcut" "Success"
    }
    
    # 6. Xbox Background Services (Intentional for users not using Game Pass/Store games)
    $xboxServices = @("XblAuthManager", "XblGameSave", "XboxNetApiSvc")
    foreach ($svc in $xboxServices) {
        try {
            $service = Get-Service -Name $svc -ErrorAction SilentlyContinue
            if ($service) {
                Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue
                Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$svc" -Name "Start" -Value 4 -ErrorAction SilentlyContinue
                Write-OptimizationLog "Disabled Xbox service: $svc" "Success"
            }
        } catch { }
    }
}

function Set-PerformanceTweaks {
    Write-Host "`n=== Applying Performance Tweaks ===" -ForegroundColor Cyan
    
    # 1. Power Throttling (Optimized for Desktops & AC power)
    $battery = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
    if ($battery) {
        Write-OptimizationLog "Battery detected. Skipping Power Throttling disable to preserve battery life." "Info"
    } else {
        [void](Set-RegistryValue -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling" -Name "PowerThrottlingOff" -Value 1)
        Write-OptimizationLog "Power Throttling disabled for desktop full performance." "Success"
    }
    
    # 2. Faster shutdown
    [void](Set-RegistryValue -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" -Name "ClearPageFileAtShutdown" -Value 0)
    
    # 3. Disable Remote Assistance
    [void](Set-RegistryValue -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PolicySystem" -Name "RemoteAssistanceAllow" -Value 0)
    
    # 4. Flush DNS cache
    Write-OptimizationLog "Flushing DNS resolver cache..." "Info"
    Clear-DnsClientCache
    ipconfig /flushdns | Out-Null
    Write-OptimizationLog "DNS cache flushed." "Success"
}

function Clear-TempFiles {
    Write-Host "`n=== Cleaning Temp Files (Age-Aware: >24h) ===" -ForegroundColor Cyan
    
    $folders = @($env:TEMP, "C:\Windows\Temp")
    $cutoff = (Get-Date).AddDays(-1)
    
    foreach ($folder in $folders) {
        if (Test-Path $folder) {
            try {
                $before = (Get-ChildItem -Path $folder -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
                if (!$before) { $before = 0 }
                
                Get-ChildItem -Path $folder -Recurse -Force -ErrorAction SilentlyContinue | 
                    Where-Object { $_.FullName -notmatch "Windows Defender" -and $_.LastWriteTime -lt $cutoff } | 
                    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                
                $after = (Get-ChildItem -Path $folder -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
                if (!$after) { $after = 0 }
                
                $reclaimed = [math]::Max(0, ($before - $after))
                $script:TotalReclaimedMB += $reclaimed
                Write-OptimizationLog ("Cleaned: {0} (Reclaimed: {1:N2} MB, Remaining: {2:N2} MB)" -f $folder, $reclaimed, $after) "Success"
            } catch {
                Write-OptimizationLog "Could not clean: $folder - $($_.Exception.Message)" "Warning"
            }
        }
    }
    
    # Crash Dumps
    $crashDumpPath = "$env:LOCALAPPDATA\CrashDumps"
    if (Test-Path $crashDumpPath) {
        $dumpSize = (Get-ChildItem -Path $crashDumpPath -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
        Get-ChildItem -Path $crashDumpPath -Recurse -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        if ($dumpSize -gt 0) {
            $script:TotalReclaimedMB += $dumpSize
            Write-OptimizationLog ("Cleaned Crash Dumps: {0:N2} MB reclaimed" -f $dumpSize) "Success"
        }
    }
}

function Clear-UpdateCache {
    Write-Host "`n=== Cleaning Windows Update Cache & Component Store ===" -ForegroundColor Cyan
    
    # 1. SoftwareDistribution Download folder
    $wuauserv = Get-Service -Name "wuauserv" -ErrorAction SilentlyContinue
    if ($wuauserv -and $wuauserv.Status -eq "Running") {
        Stop-Service -Name "wuauserv" -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
    
    $updatePath = "C:\Windows\SoftwareDistribution\Download"
    if (Test-Path $updatePath) {
        try {
            $before = (Get-ChildItem -Path $updatePath -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
            Get-ChildItem -Path $updatePath -Recurse -Force -ErrorAction SilentlyContinue | 
                Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            $after = (Get-ChildItem -Path $updatePath -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
            $reclaimed = [math]::Max(0, ($before - $after))
            $script:TotalReclaimedMB += $reclaimed
            Write-OptimizationLog ("Cleaned SoftwareDistribution Download cache ({0:N2} MB reclaimed)" -f $reclaimed) "Success"
        } catch {
            Write-OptimizationLog "Could not clean update cache: $($_.Exception.Message)" "Error"
        }
    }
    
    if ($wuauserv) {
        Start-Service -Name "wuauserv" -ErrorAction SilentlyContinue
    }
    
    # 2. DISM Component Store Cleanup (WinSxS)
    Write-Host "Running DISM Component Store Cleanup (/StartComponentCleanup)..." -ForegroundColor Yellow
    try {
        $cDriveBefore = (Get-PSDrive C).Free / 1MB
        $dismProcess = Start-Process -FilePath "dism.exe" -ArgumentList "/online /Cleanup-Image /StartComponentCleanup" -Wait -PassThru -NoNewWindow
        $cDriveAfter = (Get-PSDrive C).Free / 1MB
        $dismReclaimed = [math]::Max(0, ($cDriveAfter - $cDriveBefore))
        $script:TotalReclaimedMB += $dismReclaimed
        
        if ($dismProcess.ExitCode -eq 0) {
            Write-OptimizationLog ("DISM Component Cleanup completed successfully (~{0:N2} MB reclaimed)" -f $dismReclaimed) "Success"
        } else {
            Write-OptimizationLog ("DISM exited with code: {0}" -f $dismProcess.ExitCode) "Warning"
        }
    } catch {
        Write-OptimizationLog "Failed to run DISM component cleanup: $($_.Exception.Message)" "Warning"
    }
}

function Clear-ShaderCache {
    Write-Host "`n=== Cleaning GPU Shader Caches ===" -ForegroundColor Cyan
    
    $shaderDirs = @(
        "$env:LOCALAPPDATA\NVIDIA\DXCache",
        "$env:LOCALAPPDATA\D3DSCache",
        "$env:LOCALAPPDATA\AMD\DxCache"
    )
    
    foreach ($dir in $shaderDirs) {
        if (Test-Path $dir) {
            try {
                $beforeMB = (Get-ChildItem -Path $dir -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
                if (!$beforeMB) { $beforeMB = 0 }
                
                $totalFiles = (Get-ChildItem -Path $dir -Force -ErrorAction SilentlyContinue).Count
                
                # Delete non-locked files safely
                Get-ChildItem -Path $dir -Force -ErrorAction SilentlyContinue | ForEach-Object {
                    Remove-Item -Path $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
                }
                
                $afterMB = (Get-ChildItem -Path $dir -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
                if (!$afterMB) { $afterMB = 0 }
                
                $reclaimedMB = [math]::Max(0, ($beforeMB - $afterMB))
                $script:TotalReclaimedMB += $reclaimedMB
                
                $remainingFiles = (Get-ChildItem -Path $dir -Force -ErrorAction SilentlyContinue).Count
                Write-OptimizationLog ("Cleaned: {0} (Reclaimed: {1:N2} MB, Preserved in-use: {2} files)" -f $dir, $reclaimedMB, $remainingFiles) "Success"
            } catch {
                Write-OptimizationLog "Could not clean shader cache $dir : $($_.Exception.Message)" "Warning"
            }
        }
    }
}

function Clear-AppCaches {
    Write-Host "`n=== Cleaning App & Launcher Web Caches ===" -ForegroundColor Cyan
    
    $appCachePaths = @(
        @{ Name = "Steam HTML Cache"; Path = "$env:LOCALAPPDATA\Steam\htmlcache" },
        @{ Name = "Discord Cache"; Path = "$env:APPDATA\discord\Cache" },
        @{ Name = "Discord Code Cache"; Path = "$env:APPDATA\discord\Code Cache" }
    )
    
    foreach ($app in $appCachePaths) {
        if (Test-Path $app.Path) {
            try {
                $before = (Get-ChildItem -Path $app.Path -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
                if (!$before) { $before = 0 }
                
                Get-ChildItem -Path $app.Path -Recurse -Force -ErrorAction SilentlyContinue | 
                    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                
                $after = (Get-ChildItem -Path $app.Path -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
                if (!$after) { $after = 0 }
                
                $reclaimed = [math]::Max(0, ($before - $after))
                $script:TotalReclaimedMB += $reclaimed
                Write-OptimizationLog ("Cleaned {0}: {1:N2} MB reclaimed" -f $app.Name, $reclaimed) "Success"
            } catch {
                Write-OptimizationLog "Could not clean $($app.Name): $($_.Exception.Message)" "Warning"
            }
        }
    }
}

function Clear-DevCaches {
    Write-Host "`n=== Cleaning Developer Package Caches ===" -ForegroundColor Cyan
    
    # 1. Pip Cache Purge
    if (Get-Command python -ErrorAction SilentlyContinue) {
        try {
            $pipOutput = python -m pip cache purge 2>&1
            Write-OptimizationLog "Python pip cache purged." "Success"
        } catch { }
    }
    
    # 2. NPM Cache Verify
    if (Get-Command npm -ErrorAction SilentlyContinue) {
        try {
            $npmOutput = npm cache verify 2>&1
            Write-OptimizationLog "NPM cache verified & garbage collected." "Success"
        } catch { }
    }
    
    # 3. UV Cache Clean
    if (Get-Command uv -ErrorAction SilentlyContinue) {
        try {
            $uvOutput = uv cache clean 2>&1
            Write-OptimizationLog "UV package cache cleaned." "Success"
        } catch { }
    }
}

function Invoke-SSDTrim {
    Write-Host "`n=== Optimizing SSDs (TRIM) ===" -ForegroundColor Cyan
    
    try {
        $volumes = Get-Volume | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter }
        foreach ($vol in $volumes) {
            $disk = Get-PhysicalDisk | Where-Object { $_.DeviceID -eq (Get-Partition -DriveLetter $vol.DriveLetter -ErrorAction SilentlyContinue).DiskNumber } -ErrorAction SilentlyContinue
            
            # Run TRIM on SSDs
            Write-Host ("Invoking ReTrim on Drive {0}: ({1})..." -f $vol.DriveLetter, $vol.FileSystemLabel) -ForegroundColor Yellow
            $trimOutput = Optimize-Volume -DriveLetter $vol.DriveLetter -ReTrim -Verbose 2>&1
            Write-OptimizationLog ("SSD TRIM completed on Drive {0}:" -f $vol.DriveLetter) "Success"
        }
    } catch {
        Write-OptimizationLog "SSD TRIM optimization encountered an issue: $($_.Exception.Message)" "Warning"
    }
}

function Invoke-HealthCheck {
    Write-Host "`n=== Running System File Integrity Check (SFC) ===" -ForegroundColor Cyan
    Write-Host "Scanning Windows component integrity (this may take a few minutes)..." -ForegroundColor Yellow
    
    try {
        $sfcResult = sfc /scannow
        $outputStr = $sfcResult -join "`n"
        if ($outputStr -match "Windows Resource Protection found corrupt files and successfully repaired them") {
            Write-OptimizationLog "SFC Check: Corrupt files were found and successfully repaired." "Success"
        } elseif ($outputStr -match "did not find any integrity violations") {
            Write-OptimizationLog "SFC Check: No system integrity violations detected." "Success"
        } else {
            Write-OptimizationLog ("SFC Check completed. Output: " + (($sfcResult | Select-Object -Last 2) -join " ")) "Info"
        }
    } catch {
        Write-OptimizationLog "Failed to run SFC scan: $($_.Exception.Message)" "Error"
    }
}

# ============================================
# MAIN EXECUTION
# ============================================

Write-Host "`n========================================" -ForegroundColor Magenta
Write-Host "   Windows 11 Optimization Suite v2.0" -ForegroundColor Magenta
Write-Host "========================================" -ForegroundColor Magenta
Write-OptimizationLog "Starting optimization process..." "Info"

# 0. Safety First: Create System Restore Point
try {
    Write-Host "`n=== Creating System Restore Point ===" -ForegroundColor Cyan
    Checkpoint-Computer -Description "Before Win-Optimizer v2" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
    Write-OptimizationLog "System Restore Point created successfully." "Success"
} catch {
    Write-OptimizationLog "Failed to create Restore Point: $($_.Exception.Message). Continuing anyway..." "Warning"
}

# Run all optimizations if -All is specified
if ($All) {
    $Privacy = $true
    $Telemetry = $true
    $Bloatware = $true
    $Performance = $true
    $CleanTemp = $true
    $CleanUpdateCache = $true
    $CleanShaders = $true
    $CleanAppCaches = $true
    $TrimSSD = $true
    $CleanDev = $true
}

# Execute based on flags
if ($Telemetry) { Disable-Telemetry }
if ($Privacy) { Disable-PrivacyAnnoyances }
if ($Bloatware) { Disable-Bloatware }
if ($Performance) { Set-PerformanceTweaks }
if ($CleanTemp) { Clear-TempFiles }
if ($CleanUpdateCache) { Clear-UpdateCache }
if ($CleanShaders) { Clear-ShaderCache }
if ($CleanAppCaches) { Clear-AppCaches }
if ($CleanDev) { Clear-DevCaches }
if ($TrimSSD) { Invoke-SSDTrim }
if ($HealthCheck) { Invoke-HealthCheck }

# Summary & Telemetry
Write-Host "`n========================================" -ForegroundColor Magenta
Write-Host "   Optimization Complete!" -ForegroundColor Green
if ($script:TotalReclaimedMB -gt 0) {
    if ($script:TotalReclaimedMB -ge 1024) {
        Write-Host ("   Total Space Reclaimed: {0:N2} GB" -f ($script:TotalReclaimedMB / 1024)) -ForegroundColor Green
    } else {
        Write-Host ("   Total Space Reclaimed: {0:N2} MB" -f $script:TotalReclaimedMB) -ForegroundColor Green
    }
}
Write-Host "========================================" -ForegroundColor Magenta

# Update latest folder with log
Update-Latest -SourcePath $paths.OptimizationLog -DestName "optimization.log"

# Add to history
Add-ToHistory -Entry @{
    Type = "Optimization"
    Actions = @{
        Telemetry = $Telemetry.IsPresent
        Privacy = $Privacy.IsPresent
        Bloatware = $Bloatware.IsPresent
        Performance = $Performance.IsPresent
        CleanTemp = $CleanTemp.IsPresent
        CleanUpdateCache = $CleanUpdateCache.IsPresent
        CleanShaders = $CleanShaders.IsPresent
        CleanAppCaches = $CleanAppCaches.IsPresent
        CleanDev = $CleanDev.IsPresent
        TrimSSD = $TrimSSD.IsPresent
        HealthCheck = $HealthCheck.IsPresent
        TotalReclaimedMB = [math]::Round($script:TotalReclaimedMB, 2)
    }
    File = "optimization.log"
}

Write-Host "   Session: $($paths.SessionID)" -ForegroundColor White
Write-Host "   Log file: $($paths.OptimizationLog)" -ForegroundColor White
Write-Host "   History: $($paths.HistoryFile)" -ForegroundColor White
