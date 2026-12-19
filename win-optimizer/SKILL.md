---
name: win-optimizer
description: Performs recurring Windows maintenance, optimizes startup, purges GPU shader and developer caches, executes SSD TRIM, and removes system bloat with safety-first approach. Use this when the user asks for "maintenance", "system tune-up", "win-optimizer", "clean my startup", or "optimize windows".
---

# Win-Optimizer v2.0

This skill provides a structured, senior-level workflow for Windows 11 maintenance, performance optimization, and deep storage reclamation. It combines safety measures (restore points, registry backups) with high-impact routines (DISM component store cleanup, GPU shader clearing, SSD TRIM, developer cache management, and telemetry hardening).

## Workflow

1.  **Safety First**: Run `scripts/safety.ps1` to create a System Restore Point and backup critical registry hives before making changes.
2.  **Scan for Bloat & Caches**: Execute `scripts/analyze_system.ps1` and `scripts/analyze_privacy.ps1` to collect data on:
    *   **Startup Items**: Startup apps and delay offenders.
    *   **Active Services & Bloatware**: Telemetry, Xbox services, Delivery Optimization.
    *   **Temp & System Caches**: User temp, System temp, Windows Update cache, Crash dumps.
    *   **Extended Caches**: NVIDIA/AMD DirectX shader caches, Steam/Discord media caches, Pip/NPM dev caches.
    *   **Storage Drives**: Fixed drive free space and SSD TRIM status.
3.  **Analyze and Categorize**: Present the structured JSON output to the user with exact sizes and reclaimable space.
4.  **Execute Optimization**: Run `scripts/optimize_system.ps1` with user-selected flags:
    *   `-All` - Runs full optimization suite (Privacy, Telemetry, Bloatware, Performance, Temp, Updates/DISM, Shaders, Apps, Dev, SSD TRIM).
    *   `-CleanShaders` - Purges stale GPU DirectX/D3D shader cache (safely skips in-use files).
    *   `-CleanUpdateCache` - Clears SoftwareDistribution download cache and runs DISM Component Store cleanup (`/StartComponentCleanup`).
    *   `-TrimSSD` - Invokes ReTrim on all fixed solid-state drives.
    *   `-CleanDev` - Purges Python pip cache, verifies/compresses NPM cache, and cleans UV cache.
    *   `-CleanAppCaches` - Clears Steam HTML cache and Discord media caches.
    *   `-CleanTemp` - Clears stale temp files older than 24 hours and removes crash dumps.
    *   `-Performance` - Disables power throttling (desktop-optimized) and flushes DNS.
    *   `-Telemetry` - Disables DiagTrack, feedback data collection, and activity history.
    *   `-Privacy` - Disables Advertising ID, tailored experiences, and start menu suggestions.
    *   `-Bloatware` - Disables delivery optimization, edge startup boost, and unused Xbox background services.
    *   `-HealthCheck` - Executes System File Checker (`sfc /scannow`) to verify and repair system files.
5.  **Log Changes & Report Metrics**: Reclaimed space is tracked and reported in MB/GB. Logs are saved to `%USERPROFILE%\WinOptimizer\sessions\<session>\optimization.log`.

## Scripts

| Script | Purpose |
|--------|---------|
| `safety.ps1` | Creates restore point & registry backup before optimization |
| `analyze_system.ps1` | Scans startup items, services, bloatware status, temp files, extended caches, and SSDs |
| `analyze_privacy.ps1` | Scans telemetry services and privacy settings |
| `optimize_system.ps1` | Applies optimizations with error handling, file lock safety, and storage telemetry |
| `PathManager.ps1` | Unified path and session management for all scripts |

## Best Practices

*   **Always run safety.ps1 first** - Creates a restore point and backs up the registry.
*   **Locked File Safety** - Active games and applications have their in-use shader files and temp locks safely preserved.
*   **Never disable** SecurityHealth, Windows Defender, or critical audio/chipset drivers.
*   **Review the log** at `%USERPROFILE%\WinOptimizer\latest\optimization.log` after optimization.

## Usage Examples

```powershell
# 1. Run system and privacy diagnostics
.\analyze_system.ps1
.\analyze_privacy.ps1

# 2. Create safety backup
.\safety.ps1

# 3. Run all optimizations (includes shaders, DISM, TRIM, temp, dev caches)
.\optimize_system.ps1 -All

# 4. Run targeted storage reclamation (Shaders + Update Cache/DISM + Temp + App Caches)
.\optimize_system.ps1 -CleanShaders -CleanUpdateCache -CleanTemp -CleanAppCaches

# 5. Run hardware & integrity tune-up (SSD TRIM + SFC Health Check)
.\optimize_system.ps1 -TrimSSD -HealthCheck

# 6. Restore from backup (manual)
.\safety.ps1 -Restore
```
