# 🛠️ Primus - System Utility

[![Licence: MIT](https://img.shields.io/badge/Licence-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%2010%2F11-0078D4?logo=windows)](https://www.microsoft.com/windows)
[![Version](https://img.shields.io/badge/Version-1.5.0-success)](https://github.com/R4in84/Primus/releases)

> Primus is a collection of scripts I use to maintain, clean, and optimise Windows 10/11. It consolidates various system tasks into a single interface with built-in safety checks and logging.

> It uses native Windows tools (SFC, DISM, CHKDSK, and PowerShell) to help with system health, file system issues, and privacy settings. Supports x86, x64, and ARM64 architectures.

![Primus Main Menu](Media/Main.png)

---

## ⚡ Features

### **System Recovery** 🔄
- Create manual System Restore Points
- Basic Shadow Copy cleanup (keeps the most recent)
- Registry hive backups (SYSTEM, SOFTWARE, SAM, etc.)
- Emergency WinRE Registry restore script generation (with 5-hive integrity checks & multi-OS drive picker)
- Driver backups via DISM export
- Checks for disk space before running tasks

### **System Maintenance** 🧹
- Organised sub-menus for General and Deep cleanup tasks (plus single-pass Automated General Cleanup)
- Clean up temporary files (User + System, junction-safe with active log protection)
- Clear Prefetch cache, Explorer Run History, Installer Leftovers (preserves OS setup logs), Invalid Shortcuts (fixed drives & OneDrive Desktop), and Orphaned ProgramData (preserves GPU shader caches)
- Reset Windows Update download cache
- Clear crash dumps and error reports
- Rebuild icon and font caches (fixes visual glitches)
- Browser cleanup (supports Chromium, Firefox, Arc, and Opera variants)
- App cache deep cleaning (Discord, MS Teams, Xbox Gameplay & Apps)
- Clear BranchCache and CBS Temps (preserves Windows Installer `$PatchCache$`)
- Safely purge old and superseded driver packages from the Driver Store
- Unregister disconnected ghost/hidden devices (preserves virtual hardware adapters)
- Reset Windows Store cache
- WinSxS Component Store cleanup (Standard + Deep modes with reboot-pending safeguards)
- Clear system event logs (with explicit Security audit log warning)

### **System Diagnostics & Repair** 🔧
- Query volume dirty bits
- Read-only integrity scans
- Schedule and cancel offline repairs (one-shot boot scheduling without reboot loops)
- System File Checker (SFC) with `CBS.log` corruption & repair parsing
- DISM health checks and image scans
- DISM image repair with reboot-pending detection

### **Network Optimisation** 🌐
- Display and flush DNS/ARP caches
- Release and renew IP addresses
- Reset TCP/IP stack and Winsock (includes config & reset log backups)
- **DNS Management:** Quickly switch active adapters between Cloudflare (Standard/Security/Family), Google, Quad9, AdGuard, or automatic DHCP (IPv4 & IPv6 with resilient IPv4 fallback).
- **Network Tweaks:** Toggle advanced latency and security settings including QoS Reserved Bandwidth, Network Throttling, RSC, Nagle's Algorithm, NetBIOS, and LLMNR.

### **System Optimisation** ⚙️
- SSD TRIM and HDD defragmentation
- CompactOS system compression (Enable/Disable)
- Manage Hibernation file size (Disable / Reduced / Full)
- Toggle Windows Reserved Storage (Build 18362+)
- Shadow Copy storage limits (5GB to 20GB, with confirmation & restore-point warning)
- Basic memory usage analysis (grouped by application)
- Clear clipboard, flush standby RAM cache, and trim active working sets

### **Security & Privacy** 🛡️
- Microsoft Safety Scanner (MSERT) integration (x86/x64/ARM64 auto-detect + mandatory Authenticode signature verification)
- Reset Windows Firewall to default settings (includes rule backup)
- Windows Defender history and scan log cleanup (with automatic BitLocker 1-reboot suspension & Safe Mode loop prevention)
- Force Defender signature updates
- **Comprehensive 10-Module Privacy Suite:**
  - Control OS Telemetry, Error Reporting (WER), and CEIP Tasks
  - Manage Activity History, Inking/Typing Personalisation, and Tailored Experiences
  - Toggle Feedback Prompts, Cortana Web Search, App Advertising IDs, and global Location Services

### **System UI & Apps** ✨
- **Windows 11 UI Tweaks:** Restore the Classic Context Menu, configure power-user Explorer views, disable Start Menu Recommendations (Home/Pro & Group Policy), remove the Explorer Gallery node, and restart Explorer safely de-elevated.
- **Software & Runtimes (Winget):** Perform global application upgrades in **Standard (Non-Elevated)**, **User-Scope Only (Zero UAC)**, or **Administrator (Elevated)** mode, repair package manager indexes, and bulk-install core dependencies (Visual C++, DirectX, .NET 8 & 10).

### **User Experience & Logging** 📝
- Detection for Windows Insider / Dev Builds and Over-the-Shoulder UAC profile mismatches
- Consistent UI alignment using unified helper and toggle engines
- Locale-independent ISO-8601 logging format (YYYY-MM-DD) with automatic midnight date rollover
- Clean elevation handoff (supports paths with spaces/parentheses and closes the non-elevated parent)
- Displays reclaimed space after cleanup tasks (fast non-WMI `[System.IO.DriveInfo]` tracking)
- Session summary showing total space freed and duration (with native batch fallbacks)

---

## 🛡️ Safety Checks

| Feature | Description |
|---------|-------------|
| **Admin Check** | Automatically requests elevation (including paths with spaces/parentheses) and exits the non-elevated instance |
| **Profile Mismatch Detection** | Detects Over-the-Shoulder UAC elevation and warns when per-user modules target a different admin profile |
| **First-Run EULA** | Requires acknowledgement of risks via zero-byte state marker on first launch |
| **Confirmations & Previews** | Displays clear warnings/previews and requires `Y/N` confirmation before destructive operations |
| **Space Validation** | Checks free space via `[System.IO.DriveInfo]` and warns before heavy operations if `<2GB` free |
| **WMI Crash Guard** | Gracefully falls back if WMI is degraded so timestamps, free space, and logging still function |
| **Authenticode Verification** | Verifies a valid Microsoft Corporation digital signature before executing downloaded MSERT binaries |
| **BitLocker Safe Mode Guard** | Temporarily suspends BitLocker for 1 reboot before Safe Mode transitions and rolls back on failure |
| **De-Elevated Shell & Winget** | Respawns Explorer natively/limited and launches non-elevated Winget via one-shot Interactive Scheduled Tasks |
| **Backup Scripts** | Automatically backs up Registry (with WinRE restore script), Firewall, and Network configs |
| **Locked Files & Junctions** | Bypasses in-use files and avoids following NTFS directory junctions during cleanup |
| **Transactional Rollbacks** | Reverts Safe Mode BCD boot flags and BitLocker state if the restart command is blocked by the OS |
| **Build Awareness** | Checks build versions to prevent running unsupported features |
| **Native Exit Normalisation** | Handles expected Windows return codes (e.g., locked CHKDSK scheduling, Win10/11 TCP/IP NSI subkey) cleanly |

---

## 💻 System Requirements

| Requirement | Specification |
|-------------|---------------|
| **Operating System** | Windows 10 (Build 19041+) or Windows 11 |
| **Edition** | Pro, Enterprise, or Education (Home has limited support) |
| **Privileges** | Administrator rights required |
| **Disk Space** | Minimum 2GB free for repair tasks |

---

### ⚠️ Disclaimer

**Primus is provided "AS-IS" without any warranty.** While I've included safety checks, this utility performs modifications to system files, network settings, and security policies. 

By using this script, you acknowledge you are doing so at your own risk. I am not responsible for any data loss or system instability. **Always create a Restore Point (Option A) before running deep maintenance tasks.**

---

## 📥 Installation

1. Download `Primus.bat` from the [Releases](https://github.com/R4in84/Primus/releases) page.
2. Save it to a folder of your choice.
3. Right-click and **Run as administrator**.
