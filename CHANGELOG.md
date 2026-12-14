# 📝 Changelog

All notable changes to Primus will be documented in this file.

## [1.5.0] - 2026-12-14

### ✨ New Features

**Flexible Winget Upgrade Modes (NEW)**
- ✅ Added a 3-mode selector to **Global App Upgrade**:
  - **Standard Mode (Non-Elevated):** Runs in a visible foreground non-admin window so user-scope apps update without admin rights while machine-wide installers prompt UAC individually.
  - **User-Scope Only (Non-Elevated / Zero UAC):** Targets user-installed apps only via `--scope user`.
  - **Administrator Mode (Elevated):** Unattended elevated upgrade directly inside Primus.
- ✅ Non-elevated runs execute via a temporary limited-privilege Interactive Scheduled Task (with laptop battery support), capture the exact Winget exit code, pause for review before closing, and automatically remove all temporary files and tasks.

**Over-the-Shoulder UAC Awareness (NEW)**
- ✅ Added startup profile-mismatch detection comparing the elevated account against the active interactive desktop user (`explorer.exe` owner / `Win32_ComputerSystem`), displaying a warning screen, a `[!] PROFILE MISMATCH` header badge, and a session log entry when profiles differ.

### 🛡️ Safety & Security Hardening

**Pre-Flight Protections & Integrity Checks**
- 🛡️ **BitLocker Safe Mode Guard:** Before setting BCD Safe Mode in **Windows Defender Deep Clean**, Primus now queries BitLocker protection status (locale-safe WMI + `Get-BitLockerVolume` fallback), suspends protectors for 1 reboot to prevent Recovery Key lockouts, aborts if suspension fails, and restores BitLocker if `bcdedit` or `shutdown` fails.
- 🛡️ **MSERT Authenticode Verification:** Added mandatory `Get-AuthenticodeSignature` validation requiring a valid Microsoft Corporation signature before launching Microsoft Safety Scanner; unverified binaries are immediately deleted and blocked.
- 🛡️ **De-Elevated Explorer Restart (`:RESTART_EXPLORER`):** Replaced direct elevated `explorer.exe` launches with a native `winlogon.exe` auto-respawn check and a limited-token Task Scheduler fallback to prevent duplicate or elevated desktop shells.
- 🛡️ **Expanded Confirmations & Warnings:** Added clear info previews and `Y/N` confirmations to **Prefetch Cache**, **Windows Update Cache**, **Explorer Run History**, **Orphaned ProgramData** (bypassed during Auto Clean), and **Shadow Copy Storage Capping** (warning about older Restore Point removal), plus an explicit Security audit log warning in **Clear System Event Logs**.
- 🛡️ **Safer Cleanup Boundaries:** Removed `%WINDIR%\Installer\$PatchCache$` from BranchCache cleanup (now targets `%WINDIR%\CbsTemp` + `netsh branchcache flush`), narrowed **Installer Leftovers** to MSI/3rd-party installer logs to preserve OS setup logs, preserved all GPU shader caches in **Orphaned ProgramData**, restricted **Invalid User Shortcuts** to ready fixed local drives with OneDrive Desktop support, and hardened `:PURGE_DIR` against NTFS directory junctions and active session-log deletion.

### 🐛 Bug Fixes

**Recovery, Diagnostics & Core Modules**
- 🐛 **WinRE Registry Restore Overhaul:** Rebuilt generated `Restore_Registry.bat` with `DisableDelayedExpansion` safety, explicit `%~dp0` hive paths, 5-hive pre-flight verification, multi-OS drive selection, `.LOG1`/`.LOG2` cleanup, and copy verification.
- 🐛 **CHKDSK Boot-Loop Fix:** Replaced persistent boot scheduling with native one-shot `Win32_LogicalDisk.Chkdsk` (`OKToRunAtBootUp=$true`), eliminating Automatic Repair reboot loops on Windows 11.
- 🐛 **Standby RAM Flush (`MemFlush`):** Fixed a delayed-expansion `!` parsing bug inside the inline C# API wrapper, added `NtSetSystemInformation` status verification, and ensured token handles are properly closed.
- 🐛 **TCP/IP Stack Reset on Win10/11:** Handled the expected exit code `1` triggered by Windows' OS-protected NSI registry subkey by verifying executed reset steps and saving the full `netsh` output alongside the network backup.
- 🐛 **DNS IPv6 Isolation:** Split IPv4 and IPv6 assignment in `:APPLY_DNS` so adapters with IPv6 disabled no longer abort IPv4 DNS configuration.
- 🐛 **Elevation, Quoting & Edge-Case Fixes:** Fixed UAC elevation from folders containing spaces or parentheses, fixed QoS `100%`/`20%` text expansion in `:PROMPT_TOGGLE`, fixed `:FUNC_SFC` to inspect `CBS.log` regardless of exit code, fixed `:FUNC_WSRESET` startup races via `WaitForExit(120000)`, fixed `:FUNC_COMPACT_OS` to avoid English-only scraping and fall back to `Unknown`, fixed locale/filtering accuracy across Ghost Devices, Superseded Drivers, HDD Defrag, and `Windows.old` (`*S-1-5-32-544` + `/L`), fixed Page 2 submenu return navigation, and replaced additive exit-code counters with strict failure flags.

### 🔧 Optimisations & Refinements

**Performance & Architecture**
- 🔧 **Single-Pass Auto Clean:** Automated General Cleanup (`[X]`) now performs a single start/end space measurement instead of 20 individual folder/drive scans, significantly speeding up full cleanup runs.
- 🔧 **Faster Non-WMI Disk Tracking & Crash-Guards:** Migrated startup and space-tracking free-space checks to `[System.IO.DriveInfo]` with per-field `try/catch` guards so timestamps, free space, and logging remain functional even when WMI is degraded.
- 🔧 **Codebase Consolidation:** Streamlined internal helpers with a shared `%PS%` command macro and unified engines (`:PAUSE_RET`, `:REQUIRE_WINGET`, `:TOGGLE_PRIV_POLICY`, `:NET_STACK_RESET`, `:DISM_EVAL`, and unified `:ASK_CONFIRM`), removing redundant trampoline labels without reducing user feedback.
- 🔧 **Logging & UI Polish:** Added automatic midnight date rollover and locale time-separator normalisation in `:LOG`, plus full Windows 11 Home/Pro HKCU coverage for **Start Menu Recommendations** and **Cortana & Web Search**.

---

## [1.4.0] - 2026-10-28

### ✨ New Features

**System UI & Apps Suite (NEW)**
- ✅ Added a Windows 11 UI Tweaks module to toggle the Classic Context Menu, power-user File Explorer views, Start Menu recommendations, and Explorer Gallery clutter[cite: 2].
- ✅ Added a Software & Runtimes (Winget) module to perform global app upgrades, repair package manager indexes, and bulk-deploy core system runtimes including Visual C++, DirectX, and .NET Desktop Runtimes 8 & 10[cite: 2].

**Advanced Network Management (NEW)**
- ✅ Added a comprehensive DNS Management module to instantly switch active network adapters between Cloudflare (Standard/Security/Family), Google, Quad9, AdGuard, and automatic DHCP[cite: 2].
- ✅ Added a Network Tweaks & Latency module to safely configure QoS Reserved Bandwidth, Network Throttling, Receive Segment Coalescing (RSC), Nagle's Algorithm, NetBIOS over TCP/IP, and LLMNR Broadcasts[cite: 2].

### 🔧 Updates & Refinements

**Windows 11 26H2 Compatibility**
- 🔧 **Gallery CLSID Override:** Updated the Explorer Gallery removal tweak to target the modern Windows 11 26H2 CLSID (`edcd0212c87c`) across both native and WOW6432 registry nodes[cite: 2].

**Documentation**
- 🔧 Updated Page 3 of the built-in Help & Information module to document the new System UI & Apps category and its Winget functionalities[cite: 2].

---

## [1.3.2] - 2026-08-28

### ✨ New Features

**Privacy & Telemetry Suite Expansion**
- ✅ Added four brand-new telemetry toggles: Feedback Frequency & Prompts, Inking & Typing Personalisation, Tailored Experiences, and Location Tracking Services.
- ✅ Reorganised the Privacy menu into a logical 10-option dual-column layout, categorised smoothly by Core OS Telemetry, User Behaviour, and System Integration.

### 🐛 Bug Fixes

**Edge Cases & Logic Traps**
- 🐛 **CHKDSK False Negatives:** Normalised Windows' native Exit Code `3` as a success state to accurately report offline scan scheduling when targeting a locked, active OS volume (`%SystemDrive%`).
- 🐛 **WinSxS Parsing Error:** Resolved a nested-parentheses string parsing bug within the WinSxS Component Store Deep Image Reset module to prevent unhandled script crashes.

### 🔧 Updates & Refinements

**Framework & Interface Standardisation**
- 🔧 Standardised interactive UI toggle menus across Privacy & Telemetry modules using the unified 4-parameter `:PROMPT_TOGGLE` global helper engine.
- 🔧 Updated the built-in Help & Information module (Page 3) to accurately document the expanded privacy capabilities while ensuring pixel-perfect column indentation.

---

## [1.3.1] - 2026-08-04

### ✨ New Features

**Deep System Cleanup Expansion**
- ✅ Added dedicated Electron app cache cleaning for Discord and MS Teams.
- ✅ Added Xbox Gameplay & App Cache module, actively halting background services to unlock and purge modern UWP game containers.
- ✅ Added a native Windows BranchCache and Installer Patch Temp flush utility.
- ✅ Added Old Driver Package removal (safely enumerates `pnputil` to only remove orphaned/superseded drivers without forcing active ones).
- ✅ Added Ghost/Hidden Device cleanup (unregisters disconnected hardware while explicitly preserving virtual adapters like VMware and Hyper-V).

### 🔧 Updates & Refinements

**UI Layout & Alignment**
- 🔧 Reorganised the Deep System Cleanup menu from 10 to 16 options and adjusted column spacing to fit the menu properly.

---

## [1.3.0] - 2026-06-02

### ✨ New Features

**General Cleanup Expansion & Automation**
- ✅ Added four new targeted cleanup modules: Invalid User Shortcuts, Explorer Run History, Installer Leftovers, and Orphaned ProgramData (Spotify, NVIDIA, Discord caches).
- ✅ Introduced an Automated Execution mode (`[X] EXECUTE ALL OPERATIONS`) to sequentially run the entire 10-step general maintenance suite with a single confirmation.

**Native ARM64 Support**
- ✅ Added dynamic payload detection for Windows on ARM (ARM64) architecture in the Microsoft Safety Scanner (MSERT) module.

**Enterprise-Grade Logging & Fallbacks**
- ✅ Implemented a global `SESSION_DATE` variable for perfectly consistent, locale-independent ISO-8601 logging (`YYYY-MM-DD`) across all headers and files.
- ✅ Added native batch variable fallbacks for the session exit summary dashboard to handle restricted or failing PowerShell environments gracefully.

### 🐛 Bug Fixes

**Edge Cases & Logic Traps**
- 🐛 **Ghost Terminals:** Replaced top-level `exit /b` with a hard `exit` in the privilege escalation block to cleanly kill non-elevated parent terminals and prevent ghost windows.
- 🐛 **CHKDSK False Positives:** Added strict `errorlevel` trapping to verify that offline file system repairs actually scheduled successfully before prompting the user to reboot.
- 🐛 **WMI Storage Blocks:** Implemented a `$null` safeguard in the `CHECK_FREE_SPACE` engine to prevent false "low space" locks on systems with corrupted WMI repositories.
- 🐛 **EULA File Optimisation:** Replaced `echo.` with `type nul >` to write a pristine, 0-byte `.eula_accepted` state marker.

### 🛡️ Safety & Refinements

**Transactional Rollbacks & UX**
- 🛡️ **Safe Mode Hijack Prevention:** Added a transactional rollback to the Defender Deep Clean module. If the OS blocks the restart command, the BCD `safeboot` flag is safely reverted to prevent unexpected Safe Mode loops.
- 🔧 **Execution Speed:** Removed redundant `timeout` delays from synchronous service starts (e.g., System Restore VSS initialisation).
- 🔧 **Exit Readability:** Extended the final application termination delay to 5 seconds to allow ample time to review the reclaimed space summary.

---

## [1.2.1] - 2026-05-14

### ✨ New Features

**Memory Analysis Update**
- ✅ Updated the memory usage module to group processes by application.
- ✅ Consolidates multi-process apps (e.g., Firefox, Discord) into single entries.
- ✅ Added an "Instances" count to show active child process totals.
- ✅ Standardised column alignment for better readability in the console.
- ✅ Implemented name truncation to keep the UI within window boundaries.

**Multi-Browser Cleanup**
- ✅ Re-coded the browser cleanup engine using dynamic loops.
- ✅ Automatically detects active profiles to prevent unnecessary commands.
- ✅ Supports 14 different Chromium, Firefox, and Opera variants.

### 🔧 Updates & Refinements

**Menu & Workflow Reorganisation**
- 🔧 Reorganised maintenance tasks into more logical categories:
  - **General Cleanup**: Routine tasks (now includes Error Reports & Dumps).
  - **Deep System Cleanup**: Interactive tasks (now includes Disk Cleanup).
- 🔧 Re-ordered script subroutines to match the UI flow for easier maintenance.

**UI Layout & Logic**
- 🔧 Improved header rendering to handle special characters like ampersands (`^&`).
- 🔧 Recalibrated margins (%M0% / %M1%) for consistent vertical symmetry.
- 🔧 Simplified complex PowerShell modules into shorter, more efficient execution strings.
- 🔧 Added a detection tag for Windows Insider / Dev Builds.

---

## [1.2.0] - 2026-05-08

### ✨ New Features

**Security Tools** 🛡️ **(NEW)**
- ✅ Microsoft Safety Scanner (MSERT) integration.
  - Automated download with architecture detection (x86/x64).
  - 10-day expiration check with automatic re-download.
- ✅ Reset Windows Firewall to default settings.
  - Automatically saves current rules to timestamped `.wfw` files.
  - Safety check stops the reset if the backup fails.
- ✅ Windows Defender History Cleanup.
  - Automated Safe Mode transitions to bypass file protections.
  - Clears service history, scan logs, and threat signatures.
- ✅ Force Windows Defender signature updates.

**Privacy & Telemetry Tools** 🔒 **(NEW)**
- ✅ Toggle Windows System Telemetry (DiagTrack and dmwappushservice).
- ✅ Toggle Activity History, Timeline, and Cloud Sync.
- ✅ Toggle Error Reporting (WER) and crash report uploads.
- ✅ Toggle CEIP and Application Experience scheduled tasks.
- ✅ Toggle Cortana web results and Bing Search integration.
- ✅ Toggle App Advertising ID and cross-app tracking.

**Storage Options**
- ✅ CompactOS system compression (Enable/Disable).
- ✅ Manage Hibernation file size (Disable / Reduced / Full).
- ✅ Toggle Windows Reserved Storage (for supported builds).
- ✅ Set Shadow Copy storage limits (5GB to 20GB).

### 🔧 Updates & Refinements

**System Awareness**
- 🔧 Added build version checks to prevent running unsupported features.
- 🔧 Automated configuration snapshots for Firewall and Network settings.
- 🔧 Integrated all storage tasks with the session space tracker.

**Visuals & Logic**
- 🔧 Used box-drawing characters for critical warnings.
- 🔧 Displays current compression state before the CompactOS menu.
- 🔧 Improved service management to ensure dependencies are handled correctly.

---

## [1.1.0] - 2026-05-05

### ✨ New Features

**System Diagnostics & Repair**
- ✅ Query volume dirty bits to check for file system errors.
- ✅ Read-only integrity scans for non-destructive analysis.
- ✅ Schedule and cancel offline repairs.
- ✅ Structured WinSxS reset process with built-in safety locks.

**System Optimisation**
- ✅ SSD TRIM and HDD defragmentation (with drive type detection).
- ✅ Memory analysis for top 10 processes.
- ✅ Clear system clipboard and flush standby RAM cache.

**Maintenance & Recovery**
- ✅ Registry hive backups (SYSTEM, SOFTWARE, SAM, etc.).
- ✅ Generates a straightforward emergency Registry restore script.
- ✅ Driver backups via DISM export.
- ✅ Rebuild Windows Font Cache and DirectX shader cache.
- ✅ Purge Windows.old with post-deletion verification.

---

## [1.0.1] - 2026-04-28

### ✨ New Features

**Update & Space Tracking**
- ✅ Automated update check via GitHub API on startup.
- ✅ Displays reclaimed space after cleanup tasks.
- ✅ Tracks total session space with a summary on exit.

**Extended Browser Support**
- ✅ Added support for Thorium, Helium, Floorp, and Zen browsers.

---

## [1.0.0] - 2026-04-15

### 🎉 Initial Release
A personal collection of scripts for Windows 10/11 maintenance with built-in safety checks and logging.

### ✨ What's Included

#### **💾 System Recovery**
- ✅ Create manual System Restore Points.
- ✅ Standard Shadow Copy cleanup (keeps the most recent).
- ✅ Automated disk space checks before operations.

#### **🧹 System Maintenance**
- ✅ Cleanup of temporary files, Prefetch, and Update caches.
- ✅ Thumbnail, icon, and font cache regeneration.
- ✅ Recycle Bin purge and native Disk Cleanup integration.
- ✅ Multi-browser cache cleanup for all supported browsers.
- ✅ WinSxS store cleanup and Store cache reset.
- ✅ Clear crash dumps and system event logs.

#### **🌐 Network Tools**
- ✅ DNS and ARP cache management.
- ✅ IP address release and renew.
- ✅ TCP/IP stack and Winsock resets.

#### **🔧 System Repair**
- ✅ System File Checker (SFC) and DISM health tools.

---

## Legend

| Icon | Meaning |
|------|---------|
| 🎉 | Major Release |
| ✨ | New Feature |
| 🐛 | Bug Fix |
| 🔧 | Update / Refinement |
| 🔒 | Privacy Update |
| 🛡️ | Safety Check |

---

**Project**: [Primus](https://github.com/R4in84/Primus)  
**Author**: Chris Martin ([@R4in84](https://github.com/R4in84))  
**Licence**: [MIT](LICENSE)
