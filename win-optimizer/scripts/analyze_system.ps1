# analyze_system.ps1 - Windows 11 System Analysis Script v2.0
# Scans startup items, bloatware services, performance settings, extended caches, and SSD health
# Outputs structured JSON for easy AI parsing

# Import PathManager for unified paths
. "$PSScriptRoot\PathManager.ps1"

$ErrorActionPreference = "Continue"

$results = @{
    StartupItems = @()
    Services = @()
    BloatwareStatus = @()
    TempFolders = @()
    ExtendedCaches = @()
    DriveStatus = @()
    Status = "OK"
}

# ============================================
# 1. Scan Startup Items
# ============================================
Write-Host "Scanning Startup Items..." -ForegroundColor Cyan

$startupItems = Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location

if ($startupItems) {
    $results.StartupItems = @($startupItems | ForEach-Object {
        @{
            Name = $_.Name
            Command = $_.Command
            Location = $_.Location
            IsPotentialIssue = ($_.Name -match "OneDrive|Edge|Teams|Spotify|Discord|Steam|Ollama")
        }
    })
}

# ============================================
# 2. Check Known Bloatware Services
# ============================================
Write-Host "Checking Bloatware Services..." -ForegroundColor Cyan

$knownServices = @(
    # PC Manager & Peripherals
    @{ Name = "PCManager"; DisplayName = "PC Manager"; Category = "Bloatware" },
    @{ Name = "LGHUB"; DisplayName = "Logitech Hub"; Category = "Peripheral" },
    @{ Name = "logi_"; DisplayName = "Logitech Driver"; Category = "Peripheral" },
    # Xbox
    @{ Name = "XblAuthManager"; DisplayName = "Xbox Auth Manager"; Category = "Bloatware" },
    @{ Name = "XblGameSave"; DisplayName = "Xbox Game Save"; Category = "Bloatware" },
    @{ Name = "XboxNetApiSvc"; DisplayName = "Xbox Network API"; Category = "Bloatware" },
    # Delivery Optimization
    @{ Name = "DoSvc"; DisplayName = "Delivery Optimization"; Category = "Bloatware" },
    # Windows Search (Indexing)
    @{ Name = "WSearch"; DisplayName = "Windows Search"; Category = "System" }
)

$serviceResults = Get-Service | Where-Object { 
    $svc = $_
    ($knownServices | Where-Object { $svc.Name -match $_.Name }).Count -gt 0 
}

if ($serviceResults) {
    $results.Services = @($serviceResults | ForEach-Object {
        $svc = $_
        $info = $knownServices | Where-Object { $svc.Name -match $_.Name } | Select-Object -First 1
        @{
            Name = $svc.Name
            DisplayName = $svc.DisplayName
            Status = $svc.Status.ToString()
            StartType = $svc.StartType.ToString()
            Category = if ($info) { $info.Category } else { "Unknown" }
        }
    })
}

# ============================================
# 3. Check Bloatware/Optimization Settings
# ============================================
Write-Host "Checking System Settings..." -ForegroundColor Cyan

$systemSettings = @(
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization"; Name = "DODownloadMode"; Description = "Delivery Optimization"; Category = "Bloatware" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"; Name = "TaskbarDa"; Description = "Widgets Panel"; Category = "Feature" },
    @{ Path = "HKCU:\Software\Microsoft\Edge\Main"; Name = "StartupBoostEnabled"; Description = "Edge Startup Boost"; Category = "Bloatware" },
    @{ Path = "HKCU:\Software\Microsoft\Edge\Main"; Name = "BackgroundModeEnabled"; Description = "Edge Background Mode"; Category = "Bloatware" },
    @{ Path = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling"; Name = "PowerThrottlingOff"; Description = "Power Throttling"; Category = "Performance" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"; Name = "RotatingLockScreenEnabled"; Description = "Windows Spotlight"; Category = "Annoyance" }
)

foreach ($s in $systemSettings) {
    $val = $null
    $currentValue = "Not Configured"
    
    if (Test-Path $s.Path) {
        try {
            $val = Get-ItemProperty -Path $s.Path -Name $s.Name -ErrorAction SilentlyContinue
            if ($val -and $null -ne $val.($s.Name)) {
                $currentValue = $val.($s.Name)
            }
        } catch { }
    }
    
    $results.BloatwareStatus += @{
        Description = $s.Description
        Value = $currentValue
        Category = $s.Category
        IsIssue = ($currentValue -eq 1 -or $currentValue -eq "Enabled" -or $currentValue -eq "Not Configured")
    }
}

# ============================================
# 4. Scan Temp Folders
# ============================================
Write-Host "Scanning Temp Folders..." -ForegroundColor Cyan

$tempFolders = @(
    @{ Path = "$env:TEMP"; Name = "User Temp" },
    @{ Path = "$env:SystemRoot\Temp"; Name = "System Temp" },
    @{ Path = "$env:SystemRoot\SoftwareDistribution\Download"; Name = "Update Cache" },
    @{ Path = "$env:LOCALAPPDATA\CrashDumps"; Name = "Crash Dumps" }
)

foreach ($f in $tempFolders) {
    if (Test-Path $f.Path) {
        try {
            $size = (Get-ChildItem -Path $f.Path -Recurse -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
            if (!$size) { $size = 0 }
            
            $results.TempFolders += @{
                Name = $f.Name
                Path = $f.Path
                SizeMB = [Math]::Round($size / 1MB, 2)
            }
        } catch { }
    }
}

# ============================================
# 5. Scan Extended & App Caches (New in v2.0)
# ============================================
Write-Host "Scanning Extended & App Caches..." -ForegroundColor Cyan

$extendedScanList = @(
    @{ Name = "NVIDIA DirectX Shader Cache"; Path = "$env:LOCALAPPDATA\NVIDIA\DXCache"; Category = "GPU Shaders" },
    @{ Name = "D3D Shader Cache"; Path = "$env:LOCALAPPDATA\D3DSCache"; Category = "GPU Shaders" },
    @{ Name = "Steam HTML Cache"; Path = "$env:LOCALAPPDATA\Steam\htmlcache"; Category = "App Cache" },
    @{ Name = "Discord Media Cache"; Path = "$env:APPDATA\discord\Cache"; Category = "App Cache" },
    @{ Name = "Python Pip Cache"; Path = "$env:LOCALAPPDATA\pip\cache"; Category = "Dev Cache" },
    @{ Name = "NPM Cache"; Path = "$env:LOCALAPPDATA\npm-cache"; Category = "Dev Cache" }
)

foreach ($item in $extendedScanList) {
    if (Test-Path $item.Path) {
        try {
            $bytes = (Get-ChildItem -Path $item.Path -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
            if (!$bytes) { $bytes = 0 }
            $results.ExtendedCaches += @{
                Name = $item.Name
                Path = $item.Path
                Category = $item.Category
                SizeMB = [Math]::Round($bytes / 1MB, 2)
            }
        } catch { }
    }
}

# ============================================
# 6. Scan Fixed Drives & SSD Status
# ============================================
Write-Host "Scanning Storage Drives & SSDs..." -ForegroundColor Cyan

try {
    $volumes = Get-Volume | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter }
    foreach ($vol in $volumes) {
        $results.DriveStatus += @{
            DriveLetter = $vol.DriveLetter
            Label = $vol.FileSystemLabel
            TotalGB = [Math]::Round($vol.Size / 1GB, 2)
            FreeGB = [Math]::Round($vol.SizeRemaining / 1GB, 2)
            PercentFree = [Math]::Round(($vol.SizeRemaining / $vol.Size) * 100, 1)
        }
    }
} catch { }

# Final Output & Save
Initialize-WinOptimizerDirs
$paths = Get-WinOptimizerPaths

# Calculate total temp size safely
$totalTempSize = 0
foreach ($folder in $results.TempFolders) {
    if ($folder.SizeMB) {
        $totalTempSize += $folder.SizeMB
    }
}

# Save to session directory
$jsonOutput = $results | ConvertTo-Json -Depth 5
$jsonOutput | Out-File -FilePath $paths.AnalysisSystem -Encoding UTF8

# Also save to latest folder
Update-Latest -SourcePath $paths.AnalysisSystem -DestName "analysis_system.json"

# Add to history
Add-ToHistory -Entry @{
    Type = "SystemAnalysis"
    StartupItemsCount = $results.StartupItems.Count
    ServicesCount = $results.Services.Count
    TotalTempSizeMB = $totalTempSize
    File = "analysis_system.json"
}

# Output to console
Write-Host "`n✅ System Analysis complete." -ForegroundColor Green
Write-Host "   Session: $($paths.SessionID)" -ForegroundColor White
Write-Host "   Saved to: $($paths.AnalysisSystem)" -ForegroundColor White

# Output JSON to console for piping/AI parsing
$jsonOutput
