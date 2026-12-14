@echo off
:: ===========================================================================
:: P R I M U S  -  S Y S T E M   U T I L I T Y
:: Version 1.5.0 (Build 20261214)
:: Repository: https://github.com/R4in84/Primus
:: ===========================================================================
:: Copyright (c) 2026 Chris Martin
:: 
:: Permission is hereby granted, free of charge, to any person obtaining a copy
:: of this software and associated documentation files (the "Software"), to deal
:: in the Software without restriction, including without limitation the rights
:: to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
:: copies of the Software, and to permit persons to whom the Software is
:: furnished to do so, subject to the following conditions:
:: 
:: The above copyright notice and this permission notice shall be included in all
:: copies or substantial portions of the Software.
:: 
:: THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
:: IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
:: FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
:: AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
:: LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
:: OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
:: SOFTWARE.
:: ===========================================================================

:: Auto Admin Check / Evaluation
:CHECK_PRIVILEGES
fltmc >nul 2>&1
if not errorlevel 1 goto :START_SCRIPT
echo [SYSTEM] Requesting elevated privileges...
set "PRIMUS_SELF=%~f0"
powershell -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$q=[char]34; Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', ($q + $q + $env:PRIMUS_SELF + $q + $q) -Verb RunAs"
exit /b

:START_SCRIPT
setlocal EnableDelayedExpansion

:: Generate an invisible Backspace character for UI alignment
for /f %%A in ('"prompt $H &echo on &for %%B in (1) do rem"') do set "BS=%%A"

:: Version Information
set "PRIMUS_VERSION=1.5.0"
set "PRIMUS_BUILD=20261214"

:: Initialise Session Variables
set "SESSION_TOTAL_BYTES=0" 

:: UI Layout & Command Constants
set "M0=          "
set "M1=           "
set "M2=    "
set "SEP=----------------------------------------------------------------------------------------------------"
set "BAR================================================================================="
set "PS=powershell -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command"

:: Define Window Size: 100 Columns, 40 Lines
mode con: cols=100 lines=40
title Primus v!PRIMUS_VERSION! - System Utility
color 0F

:: Fetch OS Info from Registry (Instantaneous)
for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v ProductName 2^>nul ^| find "ProductName"') do set "OS_NAME=%%B"
for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v DisplayVersion 2^>nul ^| find "DisplayVersion"') do set "OS_VER=%%B"
for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuild 2^>nul ^| find "CurrentBuild"') do set "OS_BUILD=%%B"

:: Guard against registry failure, then apply Win11 fix if build number exists
set "DEV_TAG="
if not defined OS_NAME set "OS_NAME=Windows"
if not defined OS_BUILD set "OS_BUILD=Unknown"
if "!OS_BUILD!"=="Unknown" goto :SKIP_OS_MATH
echo(!OS_BUILD!| findstr /r "^[0-9][0-9]*$" >nul
if !errorlevel! equ 0 (
    if !OS_BUILD! GEQ 22000 set "OS_NAME=!OS_NAME:Windows 10=Windows 11!"
    if !OS_BUILD! GEQ 26340 set "DEV_TAG= Dev Build"
)
:SKIP_OS_MATH

:: Gracefully format the OS string depending on if DisplayVersion exists (e.g., LTSC/Server fallback)
set "FULL_OS=!OS_NAME!"
if defined OS_VER set "FULL_OS=!OS_NAME! (!OS_VER!)"
set "FULL_OS=!FULL_OS!!DEV_TAG!"

:: Fetch System Uptime, System Drive Free Space, Locale-Safe Time, File-Safe Timestamp, and Interactive User (Combined for speed)
set "SYS_UPTIME=N/A"
set "SYS_FREE=N/A"
set "CURRENT_TIME=00:00"
set "FILE_TIME=00000000_000000"
set "INTERACTIVE_USER=!USERNAME!"
for /f "tokens=1-5 delims=#" %%A in ('%PS% "$up='N/A'; try { $u=(New-TimeSpan -Start (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime); $up='{0}d {1}h {2}m' -f $u.Days, $u.Hours, $u.Minutes } catch {}; $df='N/A'; try { $df='{0} GB' -f ([math]::Round(([System.IO.DriveInfo]($env:SystemDrive + '\')).AvailableFreeSpace/1GB,1)) } catch {}; $t=(Get-Date).ToString('HH:mm'); $f=(Get-Date).ToString('yyyyMMdd_HHmmss'); $iu=(Get-CimInstance Win32_Process -Filter 'Name=''explorer.exe''' -ErrorAction SilentlyContinue | Select-Object -First 1 | Invoke-CimMethod -MethodName GetOwner -ErrorAction SilentlyContinue).User; if(-not $iu){$cs=(Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).UserName; if($cs){$iu=$cs -replace '^.*\\',''}}; if(-not $iu){$iu=$env:USERNAME}; ('{0}#{1}#{2}#{3}#{4}' -f $up, $df, $t, $f, $iu)" 2^>nul') do set "SYS_UPTIME=%%A" & set "SYS_FREE=%%B" & set "CURRENT_TIME=%%C" & set "FILE_TIME=%%D" & set "INTERACTIVE_USER=%%E"

:: Detect Over-the-Shoulder UAC elevation (elevated admin profile differs from interactive desktop user)
set "USER_MISMATCH=0"
if defined INTERACTIVE_USER if /i not "!INTERACTIVE_USER!"=="!USERNAME!" set "USER_MISMATCH=1"

:: Generate global ISO date from FILE_TIME for logs and UI consistency
set "SESSION_DATE=!FILE_TIME:~0,4!-!FILE_TIME:~4,2!-!FILE_TIME:~6,2!"
set "LAST_LOG_HOUR=!CURRENT_TIME:~0,2!"

:: Determine Boot State (Normal vs Safe Mode)
set "BOOT_STATUS=Normal Boot"
if defined SAFEBOOT_OPTION set "BOOT_STATUS=Safe Mode"

:: Create fixed-width strings for perfect column alignment (35 characters wide)
set "USER_STR=USER: !USERNAME!                                       "
set "UPTIME_STR=UPTIME: !SYS_UPTIME!                                       "
set "TIME_STR=SESSION: !CURRENT_TIME!                                       "

:: ---------------------------------------------------------------------------
:: INITIALISE LOGGING SYSTEM
:: ---------------------------------------------------------------------------
set "LOG_DIR=%ProgramData%\Primus\Logs"
if not exist "!LOG_DIR!" mkdir "!LOG_DIR!" >nul 2>&1 || (set "LOG_DIR=%TEMP%\Primus_Logs" & mkdir "!LOG_DIR!" >nul 2>&1)
if not exist "!LOG_DIR!" set "LOG_DIR=%TEMP%"

:: Enforce 30-Day Rolling Log Retention Policy (Silently purges old Primus logs only)
%PS% "Get-ChildItem -LiteralPath $env:LOG_DIR -Filter 'Primus_*.log' -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-30) } | Remove-Item -Force -ErrorAction SilentlyContinue" >nul 2>&1

:: Define initial Log File path
set "LOG_FILE=!LOG_DIR!\Primus_!FILE_TIME!.log"

:: Collision Safety: Prevent overwrites if PS failed or script launched twice in one second
if exist "!LOG_FILE!" set "LOG_FILE=!LOG_DIR!\Primus_!FILE_TIME!_!RANDOM!.log"

(
echo.
echo ================================================================================
echo                                    P R I M U S
echo                                    SESSION LOG
echo ================================================================================
echo  USER: !USERNAME!
echo  HOST: %COMPUTERNAME%
echo  OS:   !FULL_OS!
echo  SESSION: !CURRENT_TIME! !SESSION_DATE!
echo ================================================================================
echo.
) >> "!LOG_FILE!"

call :LOG "SYSTEM" "CORE" "Primus v!PRIMUS_VERSION! Session Initialized."
if "!USER_MISMATCH!"=="1" call :LOG "WARNING" "CORE" "Profile mismatch: elevated as !USERNAME!, interactive desktop user is !INTERACTIVE_USER!. Per-user modules will target !USERNAME!."

:: ---------------------------------------------------------------------------
:: FIRST-RUN EULA / WARNING CHECK
:: ---------------------------------------------------------------------------
set "EULA_DIR=%ProgramData%\Primus"
if not exist "!EULA_DIR!" mkdir "!EULA_DIR!" >nul 2>&1
if not exist "!EULA_DIR!" (set "EULA_DIR=%LocalAppData%\Primus" & mkdir "!EULA_DIR!" >nul 2>&1)
set "EULA_FILE=!EULA_DIR!\.eula_accepted"
if exist "!EULA_FILE!" goto :SKIP_EULA

cls
echo.
echo.
echo           ================================================================================
echo                                      P R I M U S   U T I L I T Y
echo                                      END USER LICENCE AGREEMENT
echo           ================================================================================
echo.
echo              WARNING: This utility performs deep system modifications, including
echo              file deletion, network resets, and core image adjustments.
echo.
echo              By using this software, you acknowledge that it is provided "AS IS"
echo              without warranties of any kind. You are solely responsible for any
echo              data loss or system instability that may occur.
echo.
echo              Please review the Help ^& Information module [H] before running
echo              destructive commands.
echo.
echo           ================================================================================
:EULA_PROMPT
set "eula_ans="
set /p "eula_ans=%BS%             [ ACTION ] Type ACCEPT to continue or EXIT to cancel :> "
if /i "!eula_ans!"=="EXIT" exit
if /i "!eula_ans!"=="ACCEPT" (
    type nul > "!EULA_FILE!"
    call :LOG "SYSTEM" "CORE" "User accepted first-run End User Licence Agreement."
    goto :SKIP_EULA
)
echo %M2%[ ERROR ] Invalid input. Please type ACCEPT or EXIT.
goto :EULA_PROMPT

:SKIP_EULA

if "!USER_MISMATCH!"=="1" (
    cls & echo. & echo.
    echo           ================================================================================
    echo                                   USER PROFILE MISMATCH WARNING
    echo           ================================================================================
    echo.
    echo              Elevated Account:    !USERNAME!
    echo              Active Desktop User: !INTERACTIVE_USER!
    echo.
    echo              Primus was elevated using a different administrator account than the
    echo              logged-in desktop user. System-wide modules ^(DISM, SFC, Network,
    echo              Drivers, Storage^) will work normally.
    echo.
    echo              HOWEVER, per-user modules ^(Browsers, Discord, Teams, Xbox, Thumbnails,
    echo              Shortcuts, UI Tweaks, and HKCU Privacy^) will target !USERNAME!'s
    echo              profile ^(%%AppData%%, %%LocalAppData%%, %%TEMP%%, HKCU, Desktop^) instead of
    echo              !INTERACTIVE_USER!'s profile.
    echo.
    echo           ================================================================================
    echo.
    echo              [Press any key to acknowledge and continue...]
    pause >nul
)

cls
echo.
echo.
echo.
echo           ================================================================================
echo                             Initialising Primus v!PRIMUS_VERSION! System Utility...
echo           ================================================================================
timeout /t 3 >nul

call :CHECK_UPDATES

:: ---------------------------------------------------------------------------
:: MAIN MENU DISPATCHER
:: ---------------------------------------------------------------------------
:MENU
set "CURRENT_PAGE=1"

:MENU_DRAW
cls
call :PRINT_HEADER
echo.

if "!CURRENT_PAGE!"=="2" goto :DRAW_PAGE_2

:DRAW_PAGE_1
echo %M0%-- SYSTEM RECOVERY (CRITICAL) --------------------------------------------------
echo %M1%[A] Create System Restore Point            [B] Clean Restore Points
echo %M1%[C] Backup System Registry                 [D] Backup System Drivers
echo.
echo %M0%-- SYSTEM MAINTENANCE ----------------------------------------------------------
echo %M1%[1] General Cleanup                        [2] Deep System Cleanup
echo.
echo %M0%-- SYSTEM DIAGNOSTICS ^& REPAIR -------------------------------------------------
echo %M1%[3] File System Health (CHKDSK)            [4] Core Image Repair (SFC/DISM)
echo.
echo %M0%-- NETWORK OPTIMISATION --------------------------------------------------------
echo %M1%[5] Network Cleanup                        [6] Network Reset/Repair
echo %M1%[7] DNS Management                         [8] Network Tweaks
echo.
echo %M0%-- SYSTEM OPTIMISATION ---------------------------------------------------------
echo %M1%[9] Storage Optimisation                   [10] Memory Management
echo.
echo %M0%%BAR:~0,80%
echo %M0% [N] NEXT PAGE (1/2)    [S] SYS INFO    [H] HELP ^& INFO    [Q] QUIT APPLICATION
echo.
goto :PROMPT_MAIN

:DRAW_PAGE_2
echo %M0%-- SECURITY ^& PRIVACY ----------------------------------------------------------
echo %M1%[11] Security Suite                        [12] Privacy ^& Telemetry
echo.
echo %M0%-- SYSTEM UI ^& APPS ------------------------------------------------------------
echo %M1%[13] Windows 11 UI Tweaks                  [14] Software ^& Runtimes (Winget)
echo.
echo %M0%%BAR:~0,80%
echo %M0% [P] PREV PAGE (2/2)    [S] SYS INFO    [H] HELP ^& INFO    [Q] QUIT APPLICATION
echo.

:PROMPT_MAIN
set "main_choice="
set /p "main_choice=%BS%%M0%[Selection] :> "

:: Page navigation
if /i "!main_choice!"=="N" (
    set "CURRENT_PAGE=2"
    goto :MENU_DRAW
)
if /i "!main_choice!"=="P" (
    set "CURRENT_PAGE=1"
    goto :MENU_DRAW
)

:: Global hotkeys
if /i "!main_choice!"=="S" goto :FUNC_SYSINFO
if /i "!main_choice!"=="H" goto :FUNC_HELP
if /i "!main_choice!"=="Q" goto :FUNC_EXIT

:: Page 1 selections
if /i "!main_choice!"=="A" goto :FUNC_CREATE_RESTORE
if /i "!main_choice!"=="B" goto :FUNC_CLEAN_RESTORE
if /i "!main_choice!"=="C" goto :FUNC_BACKUP_REGISTRY
if /i "!main_choice!"=="D" goto :FUNC_BACKUP_DRIVERS
if "!main_choice!"=="1" goto :SUB_MAINT_GEN
if "!main_choice!"=="2" goto :SUB_MAINT_ADV
if "!main_choice!"=="3" goto :SUB_DIAG_CHKDSK
if "!main_choice!"=="4" goto :SUB_REPAIR
if "!main_choice!"=="5" goto :SUB_NET_GEN
if "!main_choice!"=="6" goto :SUB_NET_ADV
if "!main_choice!"=="7" goto :SUB_NET_DNS
if "!main_choice!"=="8" goto :SUB_NET_TWEAKS
if "!main_choice!"=="9" goto :SUB_STORAGE
if "!main_choice!"=="10" goto :SUB_MEMORY

:: Page 2 selections
if "!main_choice!"=="11" goto :SUB_SECURITY
if "!main_choice!"=="12" goto :SUB_TELEMETRY
if "!main_choice!"=="13" goto :SUB_UI_TWEAKS
if "!main_choice!"=="14" goto :SUB_WINGET_APPS

goto :MENU_DRAW

:: ---------------------------------------------------------------------------
:: SUB-MENUS
:: ---------------------------------------------------------------------------
:SUB_MAINT_GEN
call :PRINT_SUB_HEADER "GENERAL CLEANUP"
echo %M1%[1] Clean All Temp Files           [2] Clear Prefetch Cache
echo %M1%[3] Clean Update Download Cache    [4] Clean Error Reports ^& Dumps
echo %M1%[5] Clean Thumbnail Cache          [6] Invalid User Shortcuts
echo %M1%[7] Clear Explorer Run History     [8] Clean Installer Leftovers
echo %M1%[9] Orphaned ProgramData           [10] Empty Recycle Bins
echo.
echo %M1%[X] EXECUTE ALL OPERATIONS (1-10)
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" set "AUTO_CLEAN=0" & goto :FUNC_TEMP_CLEAN
if "!choice!"=="2" set "AUTO_CLEAN=0" & goto :FUNC_PREFETCH
if "!choice!"=="3" set "AUTO_CLEAN=0" & goto :FUNC_UPDATE
if "!choice!"=="4" set "AUTO_CLEAN=0" & goto :FUNC_CRASHDUMPS
if "!choice!"=="5" set "AUTO_CLEAN=0" & goto :FUNC_THUMBNAILS
if "!choice!"=="6" set "AUTO_CLEAN=0" & goto :FUNC_INVALID_SHORTCUTS
if "!choice!"=="7" set "AUTO_CLEAN=0" & goto :FUNC_EXPLORER_RUN
if "!choice!"=="8" set "AUTO_CLEAN=0" & goto :FUNC_INSTALLER_LEFTOVERS
if "!choice!"=="9" set "AUTO_CLEAN=0" & goto :FUNC_ORPHANED_PROGRAMDATA
if "!choice!"=="10" set "AUTO_CLEAN=0" & goto :FUNC_RECYCLE
if /i "!choice!"=="X" goto :FUNC_AUTO_GEN
if /i "!choice!"=="R" goto :MENU
goto :SUB_MAINT_GEN

:SUB_MAINT_ADV
call :PRINT_SUB_HEADER "DEEP SYSTEM CLEANUP"
echo %M1%[1] Rebuild Icon ^& Thumb Cache             [2] Rebuild Windows Font Cache
echo %M1%[3] Browser Cache Deep Clean               [4] Clear Discord Cache
echo %M1%[5] Clear MS Teams Cache                   [6] Clear Xbox Gameplay ^& App Cache
echo %M1%[7] Clear BranchCache ^& CBS Temps          [8] Clear DirectX Shader Cache
echo %M1%[9] Clean Delivery Optimisation            [10] Disk Cleanup Utility
echo %M1%[11] Clean Old Driver Packages             [12] Clear Ghost / Hidden Devices
echo %M1%[13] Clean WinSxS Component Store          [14] Reset Windows Store Cache
echo %M1%[15] Purge Windows.old Installation        [16] Clear System Event Logs
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_ICON_REBUILD
if "!choice!"=="2" goto :FUNC_FONT_CACHE
if "!choice!"=="3" goto :FUNC_BROWSER_CLEAN
if "!choice!"=="4" goto :FUNC_DISCORD_CLEAN
if "!choice!"=="5" goto :FUNC_TEAMS_CLEAN
if "!choice!"=="6" goto :FUNC_XBOX_CLEAN
if "!choice!"=="7" goto :FUNC_BRANCHCACHE
if "!choice!"=="8" goto :FUNC_DIRECTX_CACHE
if "!choice!"=="9" goto :FUNC_DELIVERY_OPT
if "!choice!"=="10" goto :FUNC_DISKCLEAN
if "!choice!"=="11" goto :FUNC_DRIVER_CLEAN
if "!choice!"=="12" goto :FUNC_GHOST_CLEAN
if "!choice!"=="13" goto :FUNC_WINSXS
if "!choice!"=="14" goto :FUNC_WSRESET
if "!choice!"=="15" goto :FUNC_WINDOWS_OLD
if "!choice!"=="16" goto :FUNC_EVENTLOGS
if /i "!choice!"=="R" goto :MENU
goto :SUB_MAINT_ADV

:SUB_DIAG_CHKDSK
call :PRINT_SUB_HEADER "FILE SYSTEM HEALTH (CHKDSK)"
echo %M1%[1] Query Volume Dirty Bit                 [2] Read-Only Integrity Scan
echo %M1%[3] Schedule Offline Repair                [4] Cancel Scheduled Repair
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_CHKDSK_DIRTY
if "!choice!"=="2" goto :FUNC_CHKDSK_SCAN
if "!choice!"=="3" goto :FUNC_CHKDSK_SCHED
if "!choice!"=="4" goto :FUNC_CHKDSK_CANCEL
if /i "!choice!"=="R" goto :MENU
goto :SUB_DIAG_CHKDSK

:SUB_REPAIR
call :PRINT_SUB_HEADER "CORE IMAGE REPAIR (SFC/DISM)"
echo %M1%[1] Run System File Checker                [2] DISM Quick Image Check
echo %M1%[3] DISM Deep Image Scan                   [4] DISM Deep Image Repair
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_SFC
if "!choice!"=="2" goto :FUNC_DISM_CHECK
if "!choice!"=="3" goto :FUNC_DISM_SCAN
if "!choice!"=="4" goto :FUNC_DISM_RESTORE
if /i "!choice!"=="R" goto :MENU
goto :SUB_REPAIR

:SUB_NET_GEN
call :PRINT_SUB_HEADER "NETWORK CLEANUP"
echo %M1%[1] Display DNS Cache                      [2] Flush DNS Cache
echo %M1%[3] Display ARP Cache                      [4] Clear ARP Cache
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_DNS_DISPLAY
if "!choice!"=="2" goto :FUNC_DNS_FLUSH
if "!choice!"=="3" goto :FUNC_ARP_DISPLAY
if "!choice!"=="4" goto :FUNC_ARP_CLEAR
if /i "!choice!"=="R" goto :MENU
goto :SUB_NET_GEN

:SUB_NET_ADV
call :PRINT_SUB_HEADER "NETWORK RESET/REPAIR"
echo %M1%[1] Release IP Address                     [2] Renew IP Address
echo %M1%[3] Reset TCP/IP Stack                     [4] Reset Winsock Catalogue
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_IP_RELEASE
if "!choice!"=="2" goto :FUNC_IP_RENEW
if "!choice!"=="3" goto :FUNC_TCP_RESET
if "!choice!"=="4" goto :FUNC_WINSOCK_RESET
if /i "!choice!"=="R" goto :MENU
goto :SUB_NET_ADV

:SUB_NET_DNS
cls & echo.
echo %M2%[ PROCESS ] Querying active DNS configuration...
set "CUR_DNS="
for /f "delims=" %%A in ('%PS% "$a=@(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up'); if($a.Count -eq 0){$a=@(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {$_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Hyper-V|WSL|Loopback|VPN|WireGuard|Tailscale|TAP-|TUN|VirtualBox|VMware'})}; $d=($a | Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses | Select-Object -Unique; if($d){$d -join ' / '}else{'Automatic (DHCP)'}"') do set "CUR_DNS=%%A"
if not defined CUR_DNS set "CUR_DNS=Unknown or Disconnected"

cls
call :PRINT_SUB_HEADER "DNS MANAGEMENT"
echo %M2%      [ Active IPv4 DNS: !CUR_DNS! ]
echo.
echo %M1%[1] Cloudflare Standard (1.1.1.1 / 1.0.0.1) - Fast ^& Private
echo %M1%[2] Cloudflare Security (1.1.1.2 / 1.0.0.2) - Malware Filter
echo %M1%[3] Cloudflare Family   (1.1.1.3 / 1.0.0.3) - Malware ^& Adult Filter
echo %M1%[4] Google DNS          (8.8.8.8 / 8.8.4.4) - Reliable
echo %M1%[5] Quad9               (9.9.9.9 / 149.112.112.112) - Malware Blocking
echo %M1%[6] AdGuard             (94.140.14.14 / 94.140.15.15) - Ad Blocking
echo %M1%[7] Restore Default     (Automatic / DHCP)
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "dns_choice="
set /p "dns_choice=%BS%%M0%[Selection] :> "

if "!dns_choice!"=="1" call :APPLY_DNS "Cloudflare Standard DNS" "1.1.1.1,1.0.0.1" "2606:4700:4700::1111,2606:4700:4700::1001"
if "!dns_choice!"=="2" call :APPLY_DNS "Cloudflare Security DNS" "1.1.1.2,1.0.0.2" "2606:4700:4700::1112,2606:4700:4700::1002"
if "!dns_choice!"=="3" call :APPLY_DNS "Cloudflare Family DNS" "1.1.1.3,1.0.0.3" "2606:4700:4700::1113,2606:4700:4700::1003"
if "!dns_choice!"=="4" call :APPLY_DNS "Google DNS" "8.8.8.8,8.8.4.4" "2001:4860:4860::8888,2001:4860:4860::8844"
if "!dns_choice!"=="5" call :APPLY_DNS "Quad9 DNS" "9.9.9.9,149.112.112.112" "2620:fe::fe,2620:fe::9"
if "!dns_choice!"=="6" call :APPLY_DNS "AdGuard DNS" "94.140.14.14,94.140.15.15" "2a10:50c0::ad1:ff,2a10:50c0::ad2:ff"
if "!dns_choice!"=="7" call :APPLY_DNS "Automatic DHCP DNS" "DHCP" ""
if /i "!dns_choice!"=="R" goto :MENU
goto :SUB_NET_DNS

:SUB_NET_TWEAKS
call :PRINT_SUB_HEADER "NETWORK TWEAKS & LATENCY"
echo %M1%[1] QoS Reserved Bandwidth   (Reclaim 20%% Reserved Bandwidth)
echo %M1%[2] Network Throttling Index (Gaming / Streaming Priority)
echo %M1%[3] Receive Segment Coalesce (RSC Packet Delay / Gaming)
echo %M1%[4] Nagle's Algorithm        (TCP Packet Buffering / Latency)
echo %M1%[5] NetBIOS over TCP/IP      (Disable Legacy Protocol / Security)
echo %M1%[6] LLMNR Broadcast          (Disable Fallback DNS / Security)
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "tweak_choice="
set /p "tweak_choice=%BS%%M0%[Selection] :> "

if "!tweak_choice!"=="1" goto :FUNC_TWEAK_QOS
if "!tweak_choice!"=="2" goto :FUNC_TWEAK_THROTTLE
if "!tweak_choice!"=="3" goto :FUNC_TWEAK_RSC
if "!tweak_choice!"=="4" goto :FUNC_TWEAK_NAGLE
if "!tweak_choice!"=="5" goto :FUNC_TWEAK_NETBIOS
if "!tweak_choice!"=="6" goto :FUNC_TWEAK_LLMNR
if /i "!tweak_choice!"=="R" goto :MENU
goto :SUB_NET_TWEAKS

:SUB_STORAGE
call :PRINT_SUB_HEADER "STORAGE OPTIMISATION"
echo %M1%[1] Trim Solid State Drives (SSDs)         [2] Defragment Hard Drives (HDDs)
echo %M1%[3] CompactOS (System Compression)         [4] Hibernation Space Management
echo %M1%[5] Windows Reserved Storage               [6] Shadow Copy Storage Capping
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_TRIM_SSD
if "!choice!"=="2" goto :FUNC_DEFRAG_HDD
if "!choice!"=="3" goto :FUNC_COMPACT_OS
if "!choice!"=="4" goto :FUNC_HIBERNATE
if "!choice!"=="5" goto :FUNC_RESERVED_STORAGE
if "!choice!"=="6" goto :FUNC_VSS_LIMIT
if /i "!choice!"=="R" goto :MENU
goto :SUB_STORAGE

:SUB_MEMORY
call :PRINT_SUB_HEADER "MEMORY MANAGEMENT"
echo %M1%[1] Analyse Top Memory Consumers           [2] Clear System Clipboard
echo %M1%[3] Quick Memory Dump (Standby Cache)      [4] Flush Active Working Sets
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_MEM_ANALYSE
if "!choice!"=="2" goto :FUNC_MEM_CLIPBOARD
if "!choice!"=="3" goto :FUNC_MEM_DUMP
if "!choice!"=="4" goto :FUNC_MEM_FLUSH
if /i "!choice!"=="R" goto :MENU
goto :SUB_MEMORY

:SUB_SECURITY
call :PRINT_SUB_HEADER "SECURITY SUITE"
echo %M1%[1] Microsoft Safety Scanner (MSERT)       [2] Reset Windows Firewall
echo %M1%[3] Windows Defender Deep Clean            [4] Force Signature Update
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_MSERT_SCAN
if "!choice!"=="2" goto :FUNC_FIREWALL_RESET
if "!choice!"=="3" goto :FUNC_DEFENDER_CLEAN
if "!choice!"=="4" goto :FUNC_DEFENDER_UPDATE
if /i "!choice!"=="R" goto :MENU_DRAW
goto :SUB_SECURITY

:SUB_TELEMETRY
call :PRINT_SUB_HEADER "PRIVACY & TELEMETRY"
echo %M1%[1] Windows System Telemetry              [2] Error Reporting (WER)
echo %M1%[3] CEIP Scheduled Tasks                  [4] Activity History ^& Timeline
echo %M1%[5] Inking ^& Typing Personalisation       [6] Tailored Experiences
echo %M1%[7] Feedback Frequency ^& Prompts          [8] Cortana ^& Web Search
echo %M1%[9] App Advertising ID                    [10] Location Tracking Services
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "choice="
set /p "choice=%BS%%M0%[Selection] :> "
if "!choice!"=="1" goto :FUNC_TEL_WINDOWS
if "!choice!"=="2" goto :FUNC_TEL_WER
if "!choice!"=="3" goto :FUNC_TEL_CEIP
if "!choice!"=="4" goto :FUNC_TEL_TIMELINE
if "!choice!"=="5" goto :FUNC_TEL_INKING
if "!choice!"=="6" goto :FUNC_TEL_TAILORED
if "!choice!"=="7" goto :FUNC_TEL_FEEDBACK
if "!choice!"=="8" goto :FUNC_TEL_CORTANA
if "!choice!"=="9" goto :FUNC_TEL_APPID
if "!choice!"=="10" goto :FUNC_TEL_LOCATION
if /i "!choice!"=="R" goto :MENU_DRAW
goto :SUB_TELEMETRY

:SUB_UI_TWEAKS
call :PRINT_SUB_HEADER "WINDOWS 11 UI & EXPLORER TWEAKS"
echo %M1%[1] Classic Context Menu         (Windows 10 Style Right-Click)
echo %M1%[2] File Explorer View           (Show Extensions ^& Hidden Files)
echo %M1%[3] Start Menu Recommendations   (Hide Recent Files ^& Tips)
echo %M1%[4] Explorer Clutter             (Remove Gallery from Nav Pane)
echo.
echo %M1%[X] Restart Windows Explorer     (Instantly Apply Shell Changes)
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "ui_choice="
set /p "ui_choice=%BS%%M0%[Selection] :> "

if "!ui_choice!"=="1" goto :FUNC_UI_CONTEXT
if "!ui_choice!"=="2" goto :FUNC_UI_EXPLORER
if "!ui_choice!"=="3" goto :FUNC_UI_STARTMENU
if "!ui_choice!"=="4" goto :FUNC_UI_GALLERY
if /i "!ui_choice!"=="X" goto :FUNC_UI_RESTART
if /i "!ui_choice!"=="R" goto :MENU_DRAW
goto :SUB_UI_TWEAKS

:SUB_WINGET_APPS
call :PRINT_SUB_HEADER "SOFTWARE & RUNTIMES (WINGET)"
echo %M1%[1] Global App Upgrade       (Patch all installed software)
echo %M1%[2] Install Core Runtimes    (Deploy Visual C++, DirectX, and .NET)
echo %M1%[3] Repair Winget Source     (Reset corrupted package manager index)
call :MENU_FOOTER "R" "RETURN TO MAIN MENU"
set "win_choice="
set /p "win_choice=%BS%%M0%[Selection] :> "

if "!win_choice!"=="1" goto :FUNC_WINGET_UPGRADE
if "!win_choice!"=="2" goto :FUNC_WINGET_RUNTIMES
if "!win_choice!"=="3" goto :FUNC_WINGET_REPAIR
if /i "!win_choice!"=="R" goto :MENU_DRAW
goto :SUB_WINGET_APPS

:: ---------------------------------------------------------------------------
:: UI HEADER GENERATOR
:: ---------------------------------------------------------------------------
:PRINT_HEADER
cls
echo.
echo           ================================================================================
echo                                              P R I M U S
echo                                                v!PRIMUS_VERSION!
echo           ================================================================================
echo.
echo              [ SYSTEM STATUS ]
echo              --------------------------------------------------------------------------
echo              HOST: %COMPUTERNAME%
echo              OS:   !FULL_OS!
echo              --------------------------------------------------------------------------
echo              !USER_STR:~0,35!      STATUS: !BOOT_STATUS!
echo              !UPTIME_STR:~0,35!      %SystemDrive%\ FREE: !SYS_FREE!
echo              !TIME_STR:~0,35!      DATE: !SESSION_DATE!
if "!USER_MISMATCH!"=="1" echo              [!] PROFILE MISMATCH: Elevated as !USERNAME! ^(Desktop: !INTERACTIVE_USER!^)
echo.
echo           ================================================================================
exit /b

:PRINT_SUB_HEADER
call :PRINT_HEADER
echo.
:: Builds the string: -- TITLE -------------------
set "sub_title=-- %~1 "
set "sub_title=!sub_title!%SEP%"
:: Prints at 10-space margin, truncated at 80 characters
echo %M0%!sub_title:~0,80!
echo.
exit /b

:MENU_FOOTER
echo.
echo %M0%%BAR:~0,80%
echo %M0% [%~1] %~2
echo.
exit /b

:: ---------------------------------------------------------------------------
:: ISOLATED COMPARTMENTALIZED FUNCTIONS
:: ---------------------------------------------------------------------------

:: --- Recovery Modules ---
:FUNC_CREATE_RESTORE
cls & echo.
call :CHECK_FREE_SPACE
if !errorlevel! neq 0 (echo. & call :LOG "WARNING" "RECOVERY" "Restore Point aborted due to low disk space." & timeout /t 2 >nul & goto :MENU)
echo %M2%[ INFO ] This will create a manual system state backup.
call :ASK_CONFIRM "Create Restore Point?"
if !errorlevel! neq 0 goto :MENU
echo. & call :LOG "PROCESS" "RECOVERY" "Initiating manual System Restore Point creation..."
echo %M2%[ PROCESS ] Ensuring VSS and System Restore Services are running...
for %%S in (vss swprv srsvc) do call :SVC_ENGINE "%%S" "START"
echo %M2%[ PROCESS ] Ensuring System Protection is enabled on %SystemDrive%\...
%PS% "Enable-ComputerRestore -Drive ($env:SystemDrive + '\') -ErrorAction SilentlyContinue"
echo %M2%[ PROCESS ] Temporarily overriding Windows Restore frequency limit...
set "PREV_SR_FREQ="
for /f "tokens=3" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" /v "SystemRestorePointCreationFrequency" 2^>nul ^| find /i "SystemRestorePointCreationFrequency"') do set "PREV_SR_FREQ=%%A"
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" /v "SystemRestorePointCreationFrequency" /t REG_DWORD /d 0 /f >nul 2>&1
echo %M2%[ PROCESS ] Creating System Restore Point...
echo %M2%[ INFO ] This may take 30-60 seconds...
echo. & %PS% "try { Checkpoint-Computer -Description 'Primus_Manual_Backup' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop } catch { Write-Host ('    [ ERROR ] ' + $_.Exception.Message) -ForegroundColor Red; exit 1 }"
set "PS_ERR=!errorlevel!"
echo. & call :EVAL_STATUS !PS_ERR! "RECOVERY" "Failed to create Restore Point (Exit Code: !PS_ERR!)." "Restore Point 'Primus_Manual_Backup' created successfully."
if defined PREV_SR_FREQ (
    reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" /v "SystemRestorePointCreationFrequency" /t REG_DWORD /d !PREV_SR_FREQ! /f >nul 2>&1
) else (
    reg delete "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" /v "SystemRestorePointCreationFrequency" /f >nul 2>&1
)
call :PAUSE_RET "Main Menu" & goto :MENU

:FUNC_CLEAN_RESTORE
cls & echo.
echo %M2%[ INFO ] This will delete all but the LATEST Restore Point.
call :ASK_CONFIRM "Proceed with purge?" "RECOVERY" "User cancelled Restore Point purge."
if !errorlevel! neq 0 goto :MENU
echo. & call :LOG "PROCESS" "RECOVERY" "Initiating purge of old Shadow Copies..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Identifying VSS Shadow Copies via WMI...
echo %M2%[ INFO ] Only the most recent copy will be preserved.
echo. & %PS% "try { $vol = Get-CimInstance Win32_Volume -Filter ('DriveLetter=''' + $env:SystemDrive + '''') -ErrorAction Stop; if (-not $vol) { Write-Host '    [ ERROR ] OS volume not found.' -ForegroundColor Red; exit 1 } $shadows = @(Get-CimInstance Win32_ShadowCopy -ErrorAction Stop | Where-Object VolumeName -eq $vol.DeviceID | Sort-Object InstallDate); if ($shadows.Count -gt 1) { $toDelete = $shadows | Select-Object -First ($shadows.Count - 1); foreach ($s in $toDelete) { Write-Host ('    [ STATUS ] Purging Shadow ID: ' + $s.ID); $s | Remove-CimInstance -ErrorAction Stop } Write-Host '    [ STATUS ] Cleanup complete.' -ForegroundColor Green } else { Write-Host '    [ INFO ] Only one or zero shadow copies exist. Skipping.' -ForegroundColor Cyan } } catch { Write-Host ('    [ ERROR ] ' + $_.Exception.Message) -ForegroundColor Red; exit 1 }"
set "VSS_CLN_ERR=!errorlevel!"
call :TRACK_SPACE_END
call :EVAL_STATUS !VSS_CLN_ERR! "RECOVERY" "Shadow Copy cleanup failed (Exit Code: !VSS_CLN_ERR!)." "Shadow Copy cleanup operation completed."
call :PAUSE_RET "Main Menu" & goto :MENU

:FUNC_BACKUP_REGISTRY
cls & echo.
echo %M2%[ INFO ] This will create a bare-metal backup of your core Registry hives.
echo %M2%[ INFO ] Backups are saved to: %ProgramData%\Primus\Backups\Registry\
call :ASK_CONFIRM "Proceed with Registry Backup?"
if !errorlevel! neq 0 goto :MENU
echo. & call :LOG "PROCESS" "RECOVERY" "Initiating bare-metal Registry Hive backup..."
call :GET_TIMESTAMP
set "REG_DIR=%ProgramData%\Primus\Backups\Registry\!NOW_TIME!"
if not exist "!REG_DIR!" mkdir "!REG_DIR!" >nul 2>&1
set "REG_ERR=0"
for %%H in (SYSTEM SOFTWARE SAM SECURITY) do (
    echo %M2%[ PROCESS ] Snapshotting HKLM\%%H...
    reg save HKLM\%%H "!REG_DIR!\%%H.hiv" /y >nul 2>&1 || set "REG_ERR=1"
)
echo %M2%[ PROCESS ] Snapshotting HKU\.DEFAULT...
reg save HKU\.DEFAULT "!REG_DIR!\DEFAULT.hiv" /y >nul 2>&1 || set "REG_ERR=1"
echo %M2%[ PROCESS ] Generating WinRE Auto-Restore Script...
set "RESTORE_SCRIPT=!REG_DIR!\Restore_Registry.bat"
setlocal DisableDelayedExpansion
(
echo @echo off
echo setlocal EnableDelayedExpansion
echo cd /d "%%~dp0"
echo echo ==================================================
echo echo          PRIMUS EMERGENCY REGISTRY RESTORE
echo echo ==================================================
echo echo.
echo echo Verifying backup hive integrity...
echo for %%%%H in ^(SYSTEM SOFTWARE SAM SECURITY DEFAULT^) do ^(
echo     if not exist "%%~dp0%%%%H.hiv" ^(
echo         echo [ERROR] Missing required backup file: %%~dp0%%%%H.hiv
echo         echo [ABORT] No live registry hives were modified.
echo         pause ^& exit /b 1
echo     ^)
echo ^)
echo echo [OK] All 5 backup hives verified in: %%~dp0
echo echo.
echo echo Locating Windows installations...
echo set "OS_DRIVE="
echo set "OS_COUNT=0"
echo for %%%%D in ^(C D E F G H I J K L M N O P Q R S T U V W Y Z^) do ^(
echo     if exist "%%%%D:\Windows\System32\config\SOFTWARE" ^(
echo         set /a OS_COUNT+=1
echo         set "OS_DRIVE=%%%%D:"
echo         echo   Found Windows installation on drive: %%%%D:
echo     ^)
echo ^)
echo if !OS_COUNT! equ 0 ^(echo [ERROR] Could not find any Windows installation. ^& pause ^& exit /b 1^)
echo if !OS_COUNT! gtr 1 ^(
echo     echo.
echo     echo [WARNING] Multiple Windows installations detected.
echo     set /p "PICK_DRV=Enter target drive letter ^(e.g. C^): "
echo     set "OS_DRIVE=!PICK_DRV:~0,1!:"
echo     if not exist "!OS_DRIVE!\Windows\System32\config\SOFTWARE" ^(echo [ERROR] Invalid Windows drive: !OS_DRIVE! ^& pause ^& exit /b 1^)
echo ^)
echo echo.
echo echo [TARGET] Restoring registry hives to: !OS_DRIVE!\Windows\System32\config\
echo set /p "CONF=Type RESTORE to overwrite live hives on !OS_DRIVE!: "
echo if /i not "!CONF!"=="RESTORE" ^(echo [CANCELLED] No changes made. ^& pause ^& exit /b 0^)
echo echo.
echo echo Backing up existing hives to .bad...
echo for %%%%H in ^(SYSTEM SOFTWARE SAM SECURITY DEFAULT^) do ^(
echo     if exist "!OS_DRIVE!\Windows\System32\config\%%%%H.bad" del /f /q "!OS_DRIVE!\Windows\System32\config\%%%%H.bad" ^>nul 2^>^&1
echo     if exist "!OS_DRIVE!\Windows\System32\config\%%%%H" ren "!OS_DRIVE!\Windows\System32\config\%%%%H" "%%%%H.bad" 2^>nul
echo     del /f /q "!OS_DRIVE!\Windows\System32\config\%%%%H.LOG1" "!OS_DRIVE!\Windows\System32\config\%%%%H.LOG2" ^>nul 2^>^&1
echo ^)
echo echo.
echo echo Restoring healthy hives...
echo set "COPY_ERR=0"
echo for %%%%H in ^(SYSTEM SOFTWARE SAM SECURITY DEFAULT^) do ^(
echo     copy /y "%%~dp0%%%%H.hiv" "!OS_DRIVE!\Windows\System32\config\%%%%H" ^>nul
echo     if errorlevel 1 ^(
echo         echo [ERROR] Failed to copy %%%%H.hiv
echo         set /a COPY_ERR+=1
echo     ^)
echo ^)
echo echo.
echo if !COPY_ERR! equ 0 ^(
echo     echo [SUCCESS] All 5 registry hives restored cleanly. Close this window and restart your PC.
echo ^) else ^(
echo     echo [ERROR] !COPY_ERR! hive^(s^) failed to copy. Previous hives remain saved as *.bad.
echo ^)
echo pause
) > "%RESTORE_SCRIPT%"
endlocal
set "BACKUP_OK=0"
if !REG_ERR! equ 0 if exist "!REG_DIR!\SYSTEM.hiv" if exist "!REG_DIR!\SOFTWARE.hiv" if exist "!REG_DIR!\SAM.hiv" if exist "!REG_DIR!\SECURITY.hiv" if exist "!REG_DIR!\DEFAULT.hiv" set "BACKUP_OK=1"
if !BACKUP_OK! equ 1 (call :LOG "SUCCESS" "RECOVERY" "Registry backup successfully saved to !REG_DIR!" & echo %M2%[ STATUS ] SUCCESS: All core registry hives exported with zero errors.) else (call :LOG "ERROR" "RECOVERY" "Registry backup failed or one or more hives could not be exported." & echo %M2%[ ERROR ] FAILED: One or more registry hives failed to export cleanly.)
call :PAUSE_RET "Menu" & goto :MENU

:FUNC_BACKUP_DRIVERS
cls & echo.
echo %M2%[ INFO ] This will extract and backup all 3rd-party drivers from your system.
echo %M2%[ INFO ] Backups are saved to: %ProgramData%\Primus\Backups\Drivers\
call :ASK_CONFIRM "Proceed with Driver Backup?"
if !errorlevel! neq 0 goto :MENU
echo. & call :LOG "PROCESS" "RECOVERY" "Initiating 3rd-party driver extraction via DISM..."
call :GET_TIMESTAMP
set "DRV_DIR=%ProgramData%\Primus\Backups\Drivers\!NOW_TIME!"
mkdir "!DRV_DIR!" >nul 2>&1
echo %M2%[ PROCESS ] Exporting drivers... This may take a few minutes.
echo. & dism /online /export-driver /destination:"!DRV_DIR!"
set "DISM_ERR=!errorlevel!"
echo.
if !DISM_ERR! equ 0 (call :LOG "SUCCESS" "RECOVERY" "Drivers successfully exported to !DRV_DIR!" & echo %M2%[ STATUS ] SUCCESS: All 3rd-party drivers safely backed up.) else (call :LOG "ERROR" "RECOVERY" "Driver backup failed (Exit Code: !DISM_ERR!)." & echo %M2%[ ERROR ] FAILED: DISM encountered an error exporting drivers.)
call :PAUSE_RET "Menu" & goto :MENU

:: --- Maintenance Modules ---
:FUNC_AUTO_GEN
cls & echo.
echo %M2%[ WARNING ] THIS WILL RUN ALL GENERAL CLEANUP OPERATIONS (1-10).
echo %M2%[ WARNING ] Includes deleting Error Reports/Minidumps and EMPTYING ALL RECYCLE BINS.
echo %M2%[ INFO ] You will only be prompted this one time.
call :ASK_CONFIRM "Proceed with Automated Cleanup?"
if !errorlevel! neq 0 goto :SUB_MAINT_GEN
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Automated General Cleanup sequence (1-10)..."
call :TRACK_SPACE_START
set "AUTO_CLEAN=1"
for %%F in (TEMP_CLEAN PREFETCH UPDATE CRASHDUMPS THUMBNAILS INVALID_SHORTCUTS EXPLORER_RUN INSTALLER_LEFTOVERS ORPHANED_PROGRAMDATA RECYCLE) do call :FUNC_%%F
set "AUTO_CLEAN=0"
echo.
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Automated General Cleanup sequence complete.
call :LOG "SUCCESS" "MAINTENANCE" "Automated sequence completed."
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_TEMP_CLEAN
if "!AUTO_CLEAN!"=="0" (cls & echo.)
call :LOG "PROCESS" "MAINTENANCE" "Initiating comprehensive Temp file cleanup..."
call :TRACK_SPACE_START "%temp%|%WINDIR%\Temp"
echo %M2%[ PROCESS ] Purging User and System Temp folders...
for %%D in ("%temp%" "%WINDIR%\Temp") do call :PURGE_DIR "%%~D"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Comprehensive Temp cleanup complete (In-use files bypassed).
call :LOG "SUCCESS" "MAINTENANCE" "Temp file cleanup cycle complete."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_PREFETCH
if "!AUTO_CLEAN!"=="0" (
    cls & echo.
    echo %M2%[ INFO ] Clears Windows Prefetch launch cache ^(%WINDIR%\Prefetch^).
    echo %M2%[ INFO ] App startup may be briefly slower until Windows rebuilds the cache.
    call :ASK_CONFIRM "Proceed with Prefetch Cleanup?"
    if !errorlevel! neq 0 goto :SUB_MAINT_GEN
    echo.
)
call :LOG "PROCESS" "MAINTENANCE" "Initiating Prefetch directory cleanup..."
call :TRACK_SPACE_START "%WINDIR%\Prefetch"
echo %M2%[ PROCESS ] Clearing Prefetch directory...
del /q /s /f /a "%WINDIR%\Prefetch\*.*" >nul 2>&1
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Cleanup cycle complete (In-use files bypassed).
call :LOG "SUCCESS" "MAINTENANCE" "Prefetch cache cleared."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_UPDATE
if "!AUTO_CLEAN!"=="0" (
    cls & echo.
    echo %M2%[ INFO ] Temporarily stops Windows Update services ^(wuauserv, bits^) and
    echo %M2%[ INFO ] clears cached update downloads ^(%WINDIR%\SoftwareDistribution\Download^).
    echo %M2%[ INFO ] Any partially downloaded Windows Updates will need to re-download.
    call :ASK_CONFIRM "Proceed with Windows Update Cache Reset?"
    if !errorlevel! neq 0 goto :SUB_MAINT_GEN
    echo.
)
call :LOG "PROCESS" "MAINTENANCE" "Initiating Windows Update Cache reset..."
call :TRACK_SPACE_START "%WINDIR%\SoftwareDistribution\Download"
echo %M2%[ PROCESS ] Halting Windows Update Services...
for %%S in (wuauserv bits) do call :SVC_ENGINE "%%S" "STOP"
echo %M2%[ PROCESS ] Clearing Update Download Cache...
call :PURGE_DIR "%WINDIR%\SoftwareDistribution\Download"
echo %M2%[ PROCESS ] Restarting Services...
for %%S in (wuauserv bits) do call :SVC_ENGINE "%%S" "START"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Windows Update cache reset.
call :LOG "SUCCESS" "MAINTENANCE" "Windows Update Download Cache successfully cleared."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_CRASHDUMPS
if "!AUTO_CLEAN!"=="0" (
    cls & echo.
    echo %M2%[ WARNING ] THIS WILL DELETE ERROR REPORTS AND CRASH DUMPS ^(MINIDUMPS^).
    echo %M2%[ WARNING ] THESE FILES ARE OFTEN NEEDED TO DIAGNOSE SYSTEM CRASHES.
    call :ASK_CONFIRM "Proceed?"
    if !errorlevel! neq 0 goto :SUB_MAINT_GEN
    echo.
)
call :LOG "PROCESS" "MAINTENANCE" "Purging Error Reports and Minidumps..."
call :TRACK_SPACE_START "%ProgramData%\Microsoft\Windows\WER|%WINDIR%\Minidump"
echo %M2%[ PROCESS ] Purging Windows Error Reporting (WER) and Minidumps...
for %%D in ("%ProgramData%\Microsoft\Windows\WER" "%WINDIR%\Minidump") do call :PURGE_DIR "%%~D"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Crash dumps and error reports successfully cleared.
call :LOG "SUCCESS" "MAINTENANCE" "Crash Dumps and WER cleared."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_THUMBNAILS
if "!AUTO_CLEAN!"=="0" (cls & echo.)
call :LOG "PROCESS" "MAINTENANCE" "Initiating Windows Thumbnail Cache cleanup..."
call :TRACK_SPACE_START "%LocalAppData%\Microsoft\Windows\Explorer"
echo %M2%[ PROCESS ] Purging unlocked Windows Thumbnail Cache files...
del /q /f "%LocalAppData%\Microsoft\Windows\Explorer\thumbcache_*.db" >nul 2>&1
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Thumbnail cache cleanup complete (In-use caches skipped; use Deep Cleanup [1] for full rebuild).
call :LOG "SUCCESS" "MAINTENANCE" "Thumbnail Cache cleanup completed."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_INVALID_SHORTCUTS
if "!AUTO_CLEAN!"=="0" (
    cls & echo.
    echo %M2%[ INFO ] Scans Recent and Desktop ^(including OneDrive Desktop^) for broken .lnk shortcuts.
    echo %M2%[ INFO ] Only missing targets on ready fixed local drives are removed.
    echo %M2%[ INFO ] USB drives, network drives, Quick Access pins, and Jump Lists are preserved.
    call :ASK_CONFIRM "Proceed with Invalid Shortcut Cleanup?"
    if !errorlevel! neq 0 goto :SUB_MAINT_GEN
    echo.
    set "USER_DESKTOP=%USERPROFILE%\Desktop"
    for /f "delims=" %%D in ('%PS% "[Environment]::GetFolderPath('Desktop')" 2^>nul') do if not "%%D"=="" set "USER_DESKTOP=%%D"
)
call :LOG "PROCESS" "MAINTENANCE" "Scanning for broken/invalid user shortcuts..."
call :TRACK_SPACE_START "%AppData%\Microsoft\Windows\Recent|!USER_DESKTOP!"
echo %M2%[ PROCESS ] Scanning Recent and Desktop shortcuts on fixed local drives...
%PS% "$fixed = @([System.IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | ForEach-Object { $_.Name.Substring(0,2).ToUpper() }); $wsh = New-Object -ComObject WScript.Shell; $desk = [Environment]::GetFolderPath('Desktop'); if (-not $desk) { $desk = $env:USERPROFILE + '\Desktop' }; $dirs = @(($env:AppData + '\Microsoft\Windows\Recent'), $desk) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique; $removed = 0; foreach ($d in $dirs) { Get-ChildItem -LiteralPath $d -Filter '*.lnk' -File -ErrorAction SilentlyContinue | ForEach-Object { try { $t = $wsh.CreateShortcut($_.FullName).TargetPath; if ($t -and ($t -match '^[A-Za-z]:\\') -and ($fixed -contains $t.Substring(0,2).ToUpper()) -and (-not (Test-Path -LiteralPath $t))) { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop; $removed++ } } catch {} } }; Write-Host ('    [ STATUS ] Removed ' + $removed + ' invalid shortcut(s).') -ForegroundColor Green"
call :TRACK_SPACE_END
call :LOG "SUCCESS" "MAINTENANCE" "Invalid user shortcuts scan and cleanup completed."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_EXPLORER_RUN
if "!AUTO_CLEAN!"=="0" (
    cls & echo.
    echo %M2%[ WARNING ] THIS WILL PERMANENTLY CLEAR YOUR WIN+R RUN DIALOG HISTORY ^(RunMRU^).
    echo %M2%[ INFO ] Previously typed commands cannot be recovered once cleared.
    call :ASK_CONFIRM "Proceed with Explorer Run History Cleanup?"
    if !errorlevel! neq 0 goto :SUB_MAINT_GEN
    echo.
)
call :LOG "PROCESS" "MAINTENANCE" "Clearing Explorer Run History..."
echo %M2%[ PROCESS ] Wiping Windows Explorer RunMRU registry keys...
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU" /f >nul 2>&1 & reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU" /f >nul 2>&1
echo %M2%[ STATUS ] Explorer Run History cleared.
call :LOG "SUCCESS" "MAINTENANCE" "Explorer Run History successfully cleared."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_INSTALLER_LEFTOVERS
if "!AUTO_CLEAN!"=="0" (cls & echo.)
call :LOG "PROCESS" "MAINTENANCE" "Cleaning Installer Leftovers..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Purging MSI and 3rd-party installer leftover logs ^(OS setup logs preserved^)...
for %%F in ("%WINDIR%\MSI*.log" "%WINDIR%\DPINST.LOG" "%WINDIR%\DirectX.log" "%WINDIR%\setuptxt.txt" "%TEMP%\MSI*.log" "%TEMP%\dd_*.log" "%TEMP%\Setup Log *.txt") do del /q /f "%%~F" >nul 2>&1
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Installer leftovers cleaned.
call :LOG "SUCCESS" "MAINTENANCE" "Installer leftovers successfully purged."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_ORPHANED_PROGRAMDATA
if "!AUTO_CLEAN!"=="0" (
    cls & echo.
    echo %M2%[ INFO ] Removes empty non-system folders ^(older than 24h^) and uninstalled
    echo %M2%[ INFO ] Spotify/Discord leftovers inside %ProgramData%.
    echo %M2%[ INFO ] Active apps, system folders, and GPU shader caches are preserved.
    call :ASK_CONFIRM "Proceed with Orphaned ProgramData Cleanup?"
    if !errorlevel! neq 0 goto :SUB_MAINT_GEN
    echo.
)
call :LOG "PROCESS" "MAINTENANCE" "Scanning for orphaned ProgramData directories..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Scanning %ProgramData% for orphaned empty folders and uninstalled app caches...
if "!AUTO_CLEAN!"=="1" echo %M2%[ INFO ] Active apps, system folders, and GPU shader caches are preserved.
%PS% "$root = $env:ProgramData; $skip = '^(Microsoft|Packages|Package Cache|USOPrivate|USOShared|Windows.*|Primus|ssh|NVIDIA.*|AMD.*|ATI.*|Intel.*|regid\..*)$'; $cutoff = (Get-Date).AddDays(-1); $removed = 0; $orphans = @(@{Dir='Spotify'; Check=@(($env:AppData + '\Spotify\Spotify.exe'), ($env:LocalAppData + '\Microsoft\WindowsApps\Spotify.exe'))}, @{Dir='Discord'; Check=@(($env:LocalAppData + '\Discord\Update.exe'))}); foreach ($o in $orphans) { $p = Join-Path $root $o.Dir; if (Test-Path -LiteralPath $p) { $installed = $false; foreach ($c in $o.Check) { if (Test-Path -LiteralPath $c) { $installed = $true } }; if (-not $installed) { try { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction Stop; $removed++ } catch {} } } }; Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue | Where-Object { (-not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) -and ($_.Name -notmatch $skip) -and ($_.LastWriteTime -lt $cutoff) } | ForEach-Object { $hasFiles = Get-ChildItem -LiteralPath $_.FullName -File -Recurse -Force -ErrorAction SilentlyContinue | Select-Object -First 1; $hasLinks = Get-ChildItem -LiteralPath $_.FullName -Directory -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [System.IO.FileAttributes]::ReparsePoint } | Select-Object -First 1; if (-not $hasFiles -and -not $hasLinks) { try { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop; $removed++ } catch {} } }; Write-Host ('    [ STATUS ] Removed ' + $removed + ' orphaned ProgramData folder(s).') -ForegroundColor Green"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Orphaned ProgramData scan complete.
call :LOG "SUCCESS" "MAINTENANCE" "Orphaned ProgramData cleanup completed."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_RECYCLE
if "!AUTO_CLEAN!"=="0" (
    cls & echo.
    echo %M2%[ WARNING ] THIS WILL PERMANENTLY DELETE ALL ITEMS IN ALL RECYCLE BINS.
    call :ASK_CONFIRM "Proceed?"
    if !errorlevel! neq 0 goto :SUB_MAINT_GEN
    echo.
)
call :LOG "PROCESS" "MAINTENANCE" "Emptying system recycle bins..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Emptying all system recycle bins across all drives...
%PS% "Clear-RecycleBin -Force -ErrorAction SilentlyContinue"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Operations dispatched to all connected drives.
call :LOG "SUCCESS" "MAINTENANCE" "Recycle Bins emptied successfully."
if "!AUTO_CLEAN!"=="1" exit /b
call :PAUSE_RET & goto :SUB_MAINT_GEN

:FUNC_ICON_REBUILD
cls & echo.
echo %M2%[ WARNING ] THIS WILL RESTART THE WINDOWS EXPLORER SHELL.
echo %M2%[ INFO ] Your taskbar and desktop icons will disappear for a few seconds.
echo %M2%[ INFO ] This fixes "white" or "broken" icons and folder thumbnails.
call :ASK_CONFIRM "Proceed with Rebuild?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Windows Explorer Restart & Icon Cache Rebuild..."
call :TRACK_SPACE_START "%LocalAppData%\Microsoft\Windows\Explorer"
echo %M2%[ PROCESS ] Terminating Windows Explorer...
taskkill /f /im explorer.exe >nul 2>&1
echo %M2%[ PROCESS ] Deleting Icon and Thumbnail Cache databases...
del /f /q /a "%LocalAppData%\IconCache.db" >nul 2>&1
del /f /q /a "%LocalAppData%\Microsoft\Windows\Explorer\iconcache_*.db" >nul 2>&1
del /f /q /a "%LocalAppData%\Microsoft\Windows\Explorer\thumbcache_*.db" >nul 2>&1
echo %M2%[ PROCESS ] Restoring Windows Explorer shell...
call :RESTART_EXPLORER "NO_KILL"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Icon and Thumbnail databases have been successfully reset.
call :LOG "SUCCESS" "MAINTENANCE" "Icon and Thumbnail databases reset successfully."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_FONT_CACHE
cls & echo.
echo %M2%[ WARNING ] THIS WILL RESTART THE WINDOWS FONT CACHE SERVICE.
echo %M2%[ INFO ] This fixes garbled, corrupted, or missing text in applications.
call :ASK_CONFIRM "Proceed with Rebuild?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Windows Font Cache Rebuild..."
call :TRACK_SPACE_START "%WINDIR%\ServiceProfiles\LocalService\AppData\Local\FontCache"
echo %M2%[ PROCESS ] Stopping FontCache Service...
call :SVC_ENGINE "FontCache" "STOP"
echo %M2%[ PROCESS ] Purging Font Cache database files...
call :PURGE_DIR "%WINDIR%\ServiceProfiles\LocalService\AppData\Local\FontCache"
echo %M2%[ PROCESS ] Restarting FontCache Service...
call :SVC_ENGINE "FontCache" "START"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Font Cache databases have been successfully reset.
call :LOG "SUCCESS" "MAINTENANCE" "Font Cache reset successfully."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_BROWSER_CLEAN
cls & echo.
echo %M2%[ WARNING ] BROWSERS MUST BE CLOSED TO PERFORM A DEEP CLEAN.
echo %M2%[ INFO ] Targeted: All major Chromium, Gecko, Opera, and Arc browsers.
call :ASK_CONFIRM "Proceed with Deep Clean?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Browser Deep Clean..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Halting all browser background processes...
%PS% "Get-Process 'chrome','msedge','brave','opera','vivaldi','Arc','thorium','helium','firefox','librewolf','waterfox','floorp','zen' -ErrorAction SilentlyContinue | Stop-Process -Force"
timeout /t 1 /nobreak >nul

:: Dynamically detect and purge Chromium-based browsers
for %%B in ("Google\Chrome|Chrome" "Microsoft\Edge|Edge" "BraveSoftware\Brave-Browser|Brave" "Vivaldi|Vivaldi" "Thorium|Thorium" "imput\Helium|Helium") do for /f "tokens=1,2 delims=|" %%I in ("%%~B") do if exist "%LocalAppData%\%%~I\User Data" (echo %M2%[ PROCESS ] Purging %%J cache... & call :CLEAN_CHROMIUM "%LocalAppData%\%%~I\User Data")

:: Dynamically detect and purge Opera variants (Local + Roaming caches)
for %%B in ("Opera Software\Opera Stable|Opera" "Opera Software\Opera GX Stable|Opera GX") do for /f "tokens=1,2 delims=|" %%I in ("%%~B") do (
    if exist "%LocalAppData%\%%~I" (echo %M2%[ PROCESS ] Purging %%J cache... & call :CLEAN_OPERA "%LocalAppData%\%%~I" "%AppData%\%%~I")
)

:: Dynamically detect and purge Gecko-based browsers
for %%B in ("Mozilla\Firefox|Firefox" "librewolf|LibreWolf" "Waterfox|Waterfox" "Floorp|Floorp" "zen|Zen" "ZenBrowser|Zen") do for /f "tokens=1,2 delims=|" %%I in ("%%~B") do if exist "%LocalAppData%\%%~I\Profiles" (echo %M2%[ PROCESS ] Purging %%J cache... & call :CLEAN_GECKO "%LocalAppData%\%%~I\Profiles")

:: Dynamically detect and purge Arc Browser
for /d %%A in ("%LocalAppData%\Packages\TheBrowserCompany.Arc_*") do if exist "%%A\LocalCache\Local\Arc\User Data\" (echo %M2%[ PROCESS ] Purging Arc cache... & call :CLEAN_CHROMIUM "%%A\LocalCache\Local\Arc\User Data")

call :TRACK_SPACE_END
echo %M2%[ STATUS ] Browser Deep Clean cycle complete.
call :LOG "SUCCESS" "MAINTENANCE" "Browser Deep Clean cycle completed successfully."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_DISCORD_CLEAN
cls & echo.
echo %M2%[ WARNING ] DISCORD MUST BE CLOSED TO PERFORM A DEEP CLEAN.
call :ASK_CONFIRM "Proceed with Deep Clean?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Discord Cache Clean..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Halting Discord processes...
taskkill /f /im Discord.exe >nul 2>&1
echo %M2%[ PROCESS ] Purging Discord caches...
for %%C in ("Cache" "Code Cache" "GPUCache") do if exist "%AppData%\discord\%%~C" call :PURGE_DIR "%AppData%\discord\%%~C"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Discord Cache successfully cleared.
call :LOG "SUCCESS" "MAINTENANCE" "Discord caches purged."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_TEAMS_CLEAN
cls & echo.
echo %M2%[ WARNING ] MS TEAMS MUST BE CLOSED TO PERFORM A DEEP CLEAN.
call :ASK_CONFIRM "Proceed with Deep Clean?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating MS Teams Cache Clean..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Halting MS Teams processes...
for %%P in (Teams ms-teams msteams) do taskkill /f /im %%P.exe >nul 2>&1
echo %M2%[ PROCESS ] Purging Classic and New Teams caches...
for %%C in ("Cache" "Code Cache" "GPUCache") do if exist "%AppData%\Microsoft\Teams\%%~C" call :PURGE_DIR "%AppData%\Microsoft\Teams\%%~C"
for %%C in ("Cache" "EBWebView\GPUCache") do if exist "%LocalAppData%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\%%~C" call :PURGE_DIR "%LocalAppData%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\%%~C"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] MS Teams Cache successfully cleared.
call :LOG "SUCCESS" "MAINTENANCE" "MS Teams caches purged."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_XBOX_CLEAN
cls & echo.
echo %M2%[ WARNING ] XBOX APPS MUST BE CLOSED TO PERFORM A CLEAN.
call :ASK_CONFIRM "Proceed with Deep Clean?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Xbox Cache Clean..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Halting Xbox background processes and services...
for %%P in (XboxApp XboxPcApp GameBar GameBarFTServer) do taskkill /f /im %%P.exe >nul 2>&1
set "XBOX_RUNNING="
for %%S in (XblAuthManager XblGameSave XboxNetApiSvc) do (
    sc query "%%S" 2>nul | find "RUNNING" >nul && set "XBOX_RUNNING=!XBOX_RUNNING! %%S"
    call :SVC_ENGINE "%%S" "STOP"
)
echo %M2%[ PROCESS ] Purging Xbox App and Gameplay caches...
for %%P in ("Microsoft.XboxApp_8wekyb3d8bbwe" "Microsoft.XboxGamingOverlay_8wekyb3d8bbwe" "Microsoft.XboxIdentityProvider_8wekyb3d8bbwe" "Microsoft.XboxSpeechToTextOverlay_8wekyb3d8bbwe" "Microsoft.GamingApp_8wekyb3d8bbwe") do for %%D in ("LocalCache" "AC\INetCache" "AC\Temp") do if exist "%LocalAppData%\Packages\%%~P\%%~D" call :PURGE_DIR "%LocalAppData%\Packages\%%~P\%%~D"
if defined XBOX_RUNNING (
    echo %M2%[ PROCESS ] Restoring previously active Xbox services...
    for %%S in (!XBOX_RUNNING!) do call :SVC_ENGINE "%%S" "START"
)
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Xbox Gameplay and App Cache successfully cleared.
call :LOG "SUCCESS" "MAINTENANCE" "Xbox caches purged."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_BRANCHCACHE
cls & echo.
echo %M2%[ INFO ] This flushes local BranchCache and Windows CBS patch temp files.
echo %M2%[ INFO ] Note: Windows Installer baseline caches ^($PatchCache$^) are safely preserved.
call :ASK_CONFIRM "Proceed with Cache Flush?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating BranchCache & CBS Temp flush..."
call :TRACK_SPACE_START "%WINDIR%\CbsTemp"
echo %M2%[ PROCESS ] Flushing Windows BranchCache...
netsh branchcache flush >nul 2>&1
echo %M2%[ PROCESS ] Purging Windows CBS Temp extraction files...
if exist "%WINDIR%\CbsTemp" call :PURGE_DIR "%WINDIR%\CbsTemp"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] BranchCache and CBS Temp files successfully cleared.
call :LOG "SUCCESS" "MAINTENANCE" "BranchCache and CBS Temps flushed."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_DIRECTX_CACHE
cls & echo.
echo %M2%[ INFO ] Clearing shader caches can fix graphical glitches and stuttering.
echo %M2%[ INFO ] Note: Games may briefly stutter on next launch as shaders recompile.
call :ASK_CONFIRM "Proceed with Cache Clear?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating DirectX Shader Cache Purge..."
call :TRACK_SPACE_START "%LocalAppData%\D3DSCache|%LocalAppData%\Microsoft\DirectX Shader Cache"
echo %M2%[ PROCESS ] Purging DirectX and D3D Shader Caches...
for %%D in ("%LocalAppData%\D3DSCache" "%LocalAppData%\Microsoft\DirectX Shader Cache") do call :PURGE_DIR "%%~D"
call :TRACK_SPACE_END
echo %M2%[ STATUS ] DirectX Shader Caches successfully cleared.
call :LOG "SUCCESS" "MAINTENANCE" "DirectX Shader Caches purged."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_DELIVERY_OPT
cls & echo.
echo %M2%[ INFO ] This will clear the peer-to-peer Windows Update delivery cache.
echo %M2%[ INFO ] These files are safe to delete and can consume several gigabytes.
call :ASK_CONFIRM "Proceed with Cleanup?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Delivery Optimisation Cache Purge..."
call :TRACK_SPACE_START "%WINDIR%\SoftwareDistribution\DeliveryOptimization"
sc query dosvc >nul 2>&1
set "DOSVC_EXISTS=!errorlevel!"
if !DOSVC_EXISTS! equ 0 (
    echo %M2%[ PROCESS ] Stopping Delivery Optimisation Service ^(DoSvc^)...
    call :SVC_ENGINE "dosvc" "STOP"
) else (
    echo %M2%[ INFO ] Delivery Optimisation Service not found. Proceeding with purge...
)
echo %M2%[ PROCESS ] Purging Delivery Optimisation Cache...
call :PURGE_DIR "%WINDIR%\SoftwareDistribution\DeliveryOptimization"
if !DOSVC_EXISTS! equ 0 (
    echo %M2%[ PROCESS ] Restarting Delivery Optimisation Service...
    call :SVC_ENGINE "dosvc" "START"
)
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Delivery Optimisation Cache successfully cleared.
call :LOG "SUCCESS" "MAINTENANCE" "Delivery Optimisation Cache purged."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_DISKCLEAN
cls & echo.
call :LOG "PROCESS" "MAINTENANCE" "Initialising Windows Disk Cleanup Utility..."
echo %M2%[ PROCESS ] Initialising Windows Disk Cleanup Utility...
echo %M2%[ INFO ] Detected Logical Drives:
echo. & %PS% "Get-CimInstance Win32_LogicalDisk | Select-Object -ExpandProperty DeviceID" & echo.

:DRIVE_INPUT
set "target_drive="
set /p "target_drive=%BS%%M2%[ Selection ] Enter drive letter (e.g. C) :> "
set "target_drive=!target_drive: =!"
if defined target_drive set "target_drive=!target_drive:~0,1!"
echo(!target_drive!| findstr /i /r "^[a-z]$" >nul
if errorlevel 1 (echo. & echo %M2%[ ERROR ] Invalid format. Please enter a single drive letter ^(A-Z^). & echo. & goto :DRIVE_INPUT)
for %%i in (A B C D E F G H I J K L M N O P Q R S T U V W X Y Z) do if /i "!target_drive!"=="%%i" set "target_drive=%%i"
if not exist "!target_drive!:\" (echo. & echo %M2%[ ERROR ] Drive !target_drive!: was not found or is inaccessible. & echo %M2%[ INFO ] Please enter a valid drive letter. & echo. & goto :DRIVE_INPUT)

echo.
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Launching CleanMgr GUI for Drive !target_drive!:...
echo %M2%[ INFO ] Script will resume once Cleanup is closed.
start /wait cleanmgr /d !target_drive!
call :TRACK_SPACE_END
echo %M2%[ STATUS ] Disk Cleanup Utility session terminated.
call :LOG "SUCCESS" "MAINTENANCE" "Disk Cleanup Utility completed for Drive !target_drive!:."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_DRIVER_CLEAN
cls & echo.
echo %M2%[ WARNING ] This removes old, superseded 3rd-party driver packages.
echo %M2%[ INFO ] Active drivers and the latest driver for unplugged hardware are preserved.
call :ASK_CONFIRM "Proceed with Driver Cleanup?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating superseded Driver Store cleanup..."
call :TRACK_SPACE_START "%WINDIR%\System32\DriverStore\FileRepository"
echo %M2%[ PROCESS ] Enumerating Driver Store for superseded packages (Locale-safe)...
%PS% "$removed=0; try { $drivers = Get-WindowsDriver -Online -ErrorAction Stop; $groups = $drivers | Group-Object { ([System.IO.Path]::GetFileName($_.OriginalFileName)).ToLower() + '|' + $_.ClassName + '|' + $_.ProviderName }; foreach ($g in $groups) { if ($g.Count -gt 1) { $old = $g.Group | Sort-Object -Property @{Expression={[version]$_.Version};Descending=$true}, @{Expression={$_.Date};Descending=$true} | Select-Object -Skip 1; foreach ($d in $old) { & pnputil.exe /delete-driver $d.Driver 2>&1 | Out-Null; if ($LASTEXITCODE -eq 0) { $removed++ } } } }; Write-Host ('    [ STATUS ] Removed ' + $removed + ' superseded driver package(s).') -ForegroundColor Green } catch { Write-Host ('    [ ERROR ] Driver Store enumeration failed: ' + $_.Exception.Message) -ForegroundColor Red; exit 1 }"
set "DRV_CLN_ERR=!errorlevel!"
call :TRACK_SPACE_END
call :EVAL_STATUS !DRV_CLN_ERR! "MAINTENANCE" "Driver Store cleanup encountered an error." "Superseded driver packages cleanup completed."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_GHOST_CLEAN
cls & echo.
echo %M2%[ WARNING ] THIS WILL REMOVE ALL DISCONNECTED AND GHOST DEVICES.
echo %M2%[ INFO ] Unplugged USBs, mice, and Bluetooth devices will be forgotten.
echo %M2%[ INFO ] Currently connected hardware will NOT be touched.
call :ASK_CONFIRM "Proceed with Ghost Device Cleanup?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Ghost Device removal..."
echo %M2%[ PROCESS ] Identifying and safely removing non-present devices...
:: Strictly filter Present=$false and Status=Unknown, and exclude ROOT, SWD, HTREE, and DISPLAY
%PS% "$count=0; $ghosts=Get-PnpDevice -PresentOnly:$false -ErrorAction SilentlyContinue | Where-Object { $_.Present -eq $false -and $_.Status -eq 'Unknown' -and $_.InstanceId -notmatch '^(ROOT|SWD|HTREE|DISPLAY)\\' }; foreach($dev in $ghosts) { & pnputil.exe /remove-device $dev.InstanceId 2>&1 | Out-Null; if ($LASTEXITCODE -eq 0) { $count++ } }; Write-Host ('    [ STATUS ] Successfully unregistered ' + $count + ' disconnected ghost device(s).') -ForegroundColor Green"
call :LOG "SUCCESS" "MAINTENANCE" "Ghost device cleanup executed successfully."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_WINSXS
call :PROMPT_TOGGLE "WINDOWS COMPONENT STORE (WINSXS)" "Standard Cleanup  - Removes superseded files (Safe / Keeps Rollback)" "Deep Image Reset  - Full purge (Reclaims Max Space / Locks Updates)" "RETURN TO DEEP CLEANUP MENU"
if !errorlevel! equ 0 (echo. & echo %M2%[ INFO ] Operation cancelled. Returning... & call :LOG "WARNING" "MAINTENANCE" "User cancelled WinSxS Component Store cleanup." & timeout /t 1 >nul & goto :SUB_MAINT_ADV)
if !errorlevel! equ 1 goto :W_STANDARD
if !errorlevel! equ 2 goto :W_DEEP

:W_STANDARD
cls & call :PRINT_HEADER & echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Standard DISM Component Store Cleanup..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Initiating Standard Component Cleanup...
dism /online /cleanup-image /StartComponentCleanup
set "DISM_ERR=!errorlevel!" & if !DISM_ERR! equ 3010 set "DISM_ERR=0"
echo. & if !DISM_ERR! equ 0 call :TRACK_SPACE_END
call :EVAL_STATUS !DISM_ERR! "MAINTENANCE" "Standard Component Store Cleanup failed." "Standard Component Store Cleanup successfully dispatched."
call :PAUSE_RET & goto :SUB_MAINT_ADV

:W_DEEP
cls & call :PRINT_HEADER & echo.
echo %M2%[ WARNING ] THIS WILL PERMANENTLY REMOVE ALL UPDATE ROLLBACK FILES.
echo %M2%[ WARNING ] YOU WILL NOT BE ABLE TO UNINSTALL CURRENT WINDOWS UPDATES.
call :ASK_CONFIRM "Proceed with Deep Reset?"
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo. & call :LOG "PROCESS" "MAINTENANCE" "Initiating Deep WinSxS Base Reset..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Phase 1: Initiating Component Cleanup...
dism /online /cleanup-image /StartComponentCleanup
set "DISM_ERR=!errorlevel!"

:: Intercept Reboot Pending or Hard Errors instantly
if !DISM_ERR! equ 3010 (echo. & echo %M2%[ WARNING ] Phase 1 Reboot pending. Aborting Phase 2. & call :LOG "WARNING" "MAINTENANCE" "Phase 1 Reboot Pending." & call :PAUSE_RET & goto :SUB_MAINT_ADV)
if !DISM_ERR! neq 0 (echo. & echo %M2%[ ERROR ] Phase 1 failed [Code: !DISM_ERR!]. Aborting Phase 2. & call :LOG "ERROR" "MAINTENANCE" "Phase 1 failed." & call :PAUSE_RET & goto :SUB_MAINT_ADV)

echo. & echo %M2%[ PROCESS ] Phase 2: Performing ResetBase (Deep Purge)...
dism /online /cleanup-image /StartComponentCleanup /ResetBase
set "DISM_ERR=!errorlevel!"
call :TRACK_SPACE_END & echo.
if !DISM_ERR! equ 3010 (echo %M2%[ STATUS ] Optimised [Reboot Pending]. & call :LOG "SUCCESS" "MAINTENANCE" "Deep Reset [Reboot Pending].") else if !DISM_ERR! neq 0 (echo %M2%[ WARNING ] Phase 2 failed. & call :LOG "WARNING" "MAINTENANCE" "ResetBase failed.") else (echo %M2%[ STATUS ] Component Store fully optimised. & call :LOG "SUCCESS" "MAINTENANCE" "Deep WinSxS Base Reset completed.")
call :PAUSE_RET & goto :SUB_MAINT_ADV

:FUNC_WSRESET
cls & echo.
:: LTSC and Server Edition Guard
echo(!FULL_OS!| findstr /i "LTSC Server" >nul
if !errorlevel! equ 0 (
    echo %M2%[ WARNING ] OS DETECTED: !FULL_OS!
    echo %M2%[ WARNING ] This operating system does not natively include the Microsoft Store.
    echo.
    call :ASK_CONFIRM "Force execution anyway (Only if manually sideloaded)?" "MAINTENANCE" "User bypassed Store Reset on LTSC/Server." "2"
    if !errorlevel! neq 0 goto :SUB_MAINT_ADV
) else (
    echo %M2%[ INFO ] This will reset the Microsoft Store cache.
    echo %M2%[ INFO ] A blank command prompt will open temporarily, followed by the Store.
    call :ASK_CONFIRM "Proceed with Store Reset?" "MAINTENANCE" "User cancelled Windows Store Cache reset."
    if !errorlevel! neq 0 goto :SUB_MAINT_ADV
)
echo.
where wsreset.exe >nul 2>&1
if errorlevel 1 (
    echo %M2%[ ERROR ] wsreset.exe was not found on this system.
    call :LOG "ERROR" "MAINTENANCE" "wsreset.exe not found. Microsoft Store may not be installed."
    call :PAUSE_RET "Menu" & goto :SUB_MAINT_ADV
)
call :LOG "PROCESS" "MAINTENANCE" "Resetting Windows Store Cache (wsreset)..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Resetting Windows Store Cache...
echo %M2%[ INFO ] The Microsoft Store will open when complete.
echo %M2%[ INFO ] Applying 120-second timeout safeguard...
echo.
:: Start wsreset and wait directly on its process handle (no startup race) with 120s timeout
%PS% "try { $p = Start-Process -FilePath 'wsreset.exe' -PassThru -ErrorAction Stop; if (-not $p.WaitForExit(120000)) { try { $p.Kill() } catch {}; exit 2 }; exit 0 } catch { exit 1 }" >nul 2>&1
set "WS_ERR=!errorlevel!"
if !WS_ERR! equ 2 (taskkill /f /im wsreset.exe >nul 2>&1 & echo %M2%[ WARNING ] Operation timed out and was force-closed. & call :LOG "WARNING" "MAINTENANCE" "wsreset.exe hung and was terminated after 120s.")
if !WS_ERR! equ 1 (echo %M2%[ ERROR ] Failed to launch wsreset.exe. & call :LOG "ERROR" "MAINTENANCE" "Failed to start wsreset.exe.")
if !WS_ERR! equ 0 (call :TRACK_SPACE_END & echo %M2%[ STATUS ] Windows Store Cache successfully reset. & call :LOG "SUCCESS" "MAINTENANCE" "Windows Store Cache reset completed.")
call :PAUSE_RET "Menu" & goto :SUB_MAINT_ADV

:FUNC_WINDOWS_OLD
cls & echo.
echo %M2%[ WARNING ] THIS WILL PERMANENTLY DELETE YOUR PREVIOUS WINDOWS INSTALLATION.
echo %M2%[ WARNING ] YOU WILL NOT BE ABLE TO ROLL BACK TO YOUR PREVIOUS OS VERSION.
echo.
call :ASK_CONFIRM "Proceed with Windows.old Purge?" "MAINTENANCE" "User cancelled Windows.old purge."
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
if not exist "%SystemDrive%\Windows.old" (
    echo %M2%[ INFO ] Windows.old directory not found. System is already clean.
    call :LOG "INFO" "MAINTENANCE" "Windows.old purge skipped. Directory not present."
    call :PAUSE_RET "Menu" & goto :SUB_MAINT_ADV
)
call :LOG "PROCESS" "MAINTENANCE" "Initiating Windows.old Purge. Bypassing TrustedInstaller..."
call :TRACK_SPACE_START "%SystemDrive%\Windows.old"
echo %M2%[ PROCESS ] Stripping TrustedInstaller permissions from Windows.old...
echo %M2%[ INFO ] This may take several minutes depending on folder size...
:: Locale-independent Administrators SID (*S-1-5-32-544) with /L to avoid following junctions out of Windows.old
icacls "%SystemDrive%\Windows.old" /setowner "*S-1-5-32-544" /T /C /L /Q >nul 2>&1
if !errorlevel! neq 0 call :LOG "WARNING" "MAINTENANCE" "icacls /setowner encountered issues (Code: !errorlevel!). Some files may resist permission changes."
icacls "%SystemDrive%\Windows.old" /grant "*S-1-5-32-544:F" /T /C /L /Q >nul 2>&1
if !errorlevel! neq 0 call :LOG "WARNING" "MAINTENANCE" "icacls /grant encountered issues (Code: !errorlevel!). Some files may resist deletion."
echo %M2%[ PROCESS ] Deleting previous OS files...
rd /s /q "%SystemDrive%\Windows.old" >nul 2>&1
call :TRACK_SPACE_END
echo.
if exist "%SystemDrive%\Windows.old" (
    echo %M2%[ WARNING ] Some files were locked by the system. Partial deletion achieved.
    echo %M2%[ INFO ] A system reboot and manual deletion may be required to clear the rest.
    call :LOG "WARNING" "MAINTENANCE" "Windows.old partially purged (some files locked or permission denied)."
) else (
    echo %M2%[ STATUS ] Windows.old previous installation successfully deleted.
    call :LOG "SUCCESS" "MAINTENANCE" "Windows.old directory successfully purged."
)
call :PAUSE_RET "Menu" & goto :SUB_MAINT_ADV

:FUNC_EVENTLOGS
cls & echo.
echo %M2%[ WARNING ] THIS WILL PERMANENTLY DELETE ALL HISTORICAL WINDOWS EVENT LOGS.
echo %M2%[ WARNING ] INCLUDES THE SECURITY AUDIT LOG ^(logons, policy changes, forensics^)
echo %M2%[ WARNING ] AS WELL AS APPLICATION, SYSTEM, AND SETUP DIAGNOSTIC LOGS.
call :ASK_CONFIRM "Proceed?" "MAINTENANCE" "User cancelled Event Log purge."
if !errorlevel! neq 0 goto :SUB_MAINT_ADV
echo.
call :LOG "PROCESS" "MAINTENANCE" "Clearing all Windows Event Viewer Logs..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Clearing Windows Event Viewer Logs (This may take a moment)...
set "LOG_SUCCESS=0" & set "LOG_FAIL=0"
for /f "tokens=*" %%A in ('wevtutil.exe el') do (
    wevtutil.exe cl "%%A" >nul 2>&1
    if !errorlevel! equ 0 (set /a LOG_SUCCESS+=1) else (set /a LOG_FAIL+=1)
)
call :TRACK_SPACE_END
echo.
if !LOG_FAIL! equ 0 (
    echo %M2%[ STATUS ] All !LOG_SUCCESS! Event Viewer logs have been successfully flushed.
    call :LOG "SUCCESS" "MAINTENANCE" "Event Viewer Logs completely flushed (!LOG_SUCCESS! cleared)."
) else (
    echo %M2%[ WARNING ] Flushed !LOG_SUCCESS! logs. !LOG_FAIL! logs were locked or restricted.
    echo %M2%[ INFO ] Some analytical logs are actively in use by the OS and cannot be cleared.
    call :LOG "WARNING" "MAINTENANCE" "Event Logs partially flushed (!LOG_SUCCESS! cleared, !LOG_FAIL! locked)."
)
call :PAUSE_RET "Menu" & goto :SUB_MAINT_ADV

:: --- Diagnostic Modules ---
:FUNC_CHKDSK_DIRTY
cls & echo.
call :LOG "PROCESS" "DIAGNOSTICS" "Querying volume dirty bit for %SystemDrive%..."
echo %M2%[ PROCESS ] Querying %SystemDrive% for file system errors...
echo. & fsutil dirty query %SystemDrive%
call :LOG "SUCCESS" "DIAGNOSTICS" "Volume dirty bit queried successfully."
call :PAUSE_RET & goto :SUB_DIAG_CHKDSK

:FUNC_CHKDSK_SCAN
cls & echo.
echo %M2%[ INFO ] This will run a read-only integrity scan on %SystemDrive%.
echo %M2%[ INFO ] It will not attempt to fix errors and will not lock the drive.
call :ASK_CONFIRM "Proceed with Scan?"
if !errorlevel! neq 0 goto :SUB_DIAG_CHKDSK
echo.
call :LOG "PROCESS" "DIAGNOSTICS" "Initiating read-only CHKDSK scan on %SystemDrive%..."
echo %M2%[ PROCESS ] Running CHKDSK in read-only mode. This may take a few minutes...
echo. & chkdsk %SystemDrive%
set "CHK_ERR=!errorlevel!"
echo.
if !CHK_ERR! equ 0 (call :LOG "SUCCESS" "DIAGNOSTICS" "Read-only CHKDSK completed with no major errors.") else (call :LOG "WARNING" "DIAGNOSTICS" "Read-only CHKDSK detected errors or encountered an issue (Exit Code: !CHK_ERR!).")
call :PAUSE_RET & goto :SUB_DIAG_CHKDSK

:FUNC_CHKDSK_SCHED
cls & echo.
echo %M2%[ WARNING ] This will schedule a full repair of %SystemDrive% on the next reboot.
echo %M2%[ WARNING ] The repair can take anywhere from 10 minutes to over an hour.
call :ASK_CONFIRM "Schedule offline repair?"
if !errorlevel! neq 0 goto :SUB_DIAG_CHKDSK
echo.
call :LOG "PROCESS" "DIAGNOSTICS" "Scheduling offline CHKDSK repair for next reboot..."
echo %M2%[ PROCESS ] Scheduling one-shot boot-time volume repair (Locale-safe)...
%PS% "try { $disk = Get-CimInstance Win32_LogicalDisk -Filter ('DeviceID=''' + $env:SystemDrive + '''') -ErrorAction Stop; $res = Invoke-CimMethod -InputObject $disk -MethodName Chkdsk -Arguments @{ FixErrors=$true; VigorousIndexCheck=$false; SkipFolderCycle=$false; ForceDismount=$false; RecoverBadSectors=$false; OKToRunAtBootUp=$true } -ErrorAction Stop; if ($res.ReturnValue -ne 0 -and $res.ReturnValue -ne 1) { exit $res.ReturnValue } } catch { exit 1 }" >nul 2>&1
set "CHK_ERR=!errorlevel!"
if !CHK_ERR! equ 0 (
    echo %M2%[ STATUS ] Repair successfully scheduled for the next system restart.
    call :LOG "SUCCESS" "DIAGNOSTICS" "Offline CHKDSK repair scheduled successfully."
    echo. & call :ASK_REBOOT "File System Repair"
) else (
    echo %M2%[ ERROR ] Failed to schedule repair ^(Exit Code: !CHK_ERR!^). Check registry permissions.
    call :LOG "ERROR" "DIAGNOSTICS" "Failed to schedule offline CHKDSK repair (Exit Code: !CHK_ERR!)."
    call :PAUSE_RET
)
goto :SUB_DIAG_CHKDSK

:FUNC_CHKDSK_CANCEL
cls & echo.
echo %M2%[ INFO ] This will cancel any pending CHKDSK operations scheduled for boot.
call :ASK_CONFIRM "Cancel scheduled repair?"
if !errorlevel! neq 0 goto :SUB_DIAG_CHKDSK
echo.
call :LOG "PROCESS" "DIAGNOSTICS" "Cancelling scheduled offline CHKDSK repair..."
echo %M2%[ PROCESS ] Restoring default boot behaviour...
chkntfs /d >nul 2>&1
call :EVAL_STATUS !errorlevel! "DIAGNOSTICS" "Failed to cancel scheduled CHKDSK operations." "Scheduled boot scans have been cancelled."
call :PAUSE_RET & goto :SUB_DIAG_CHKDSK

:: --- Repair Modules ---
:FUNC_SFC
cls & echo.
call :CHECK_FREE_SPACE
if !errorlevel! neq 0 (echo. & call :LOG "WARNING" "REPAIR" "SFC Scan aborted due to low disk space." & timeout /t 2 >nul & goto :SUB_REPAIR)
call :LOG "PROCESS" "REPAIR" "Initiating System File Checker (SFC /scannow)..."
echo %M2%[ PROCESS ] Initiating System File Checker...
set "LOG_START=0"
if exist "%WINDIR%\Logs\CBS\CBS.log" for /f %%A in ('find /v /c "" ^< "%WINDIR%\Logs\CBS\CBS.log" 2^>nul') do set "LOG_START=%%A"
sfc /scannow
set "SFC_ERR=!errorlevel!"
set "LOG_END=0"
if exist "%WINDIR%\Logs\CBS\CBS.log" for /f %%A in ('find /v /c "" ^< "%WINDIR%\Logs\CBS\CBS.log" 2^>nul') do set "LOG_END=%%A"
set /a LOG_DIFF=LOG_END-LOG_START
if !LOG_DIFF! lss 0 set /a LOG_DIFF=LOG_END
if !LOG_DIFF! gtr 100000 set "LOG_DIFF=100000"
if !LOG_DIFF! leq 0 (
    echo.
    if !SFC_ERR! neq 0 (
        echo %M2%[ ERROR ] SFC failed ^(Exit Code: !SFC_ERR!^) and no new CBS.log entries were written.
        call :LOG "ERROR" "REPAIR" "SFC failed (Exit Code: !SFC_ERR!) with no new CBS log output."
    ) else (
        echo %M2%[ WARNING ] Could not read new SFC log output. Check CBS.log manually.
        call :LOG "WARNING" "REPAIR" "SFC completed but CBS log output could not be parsed."
    )
    echo %M2%[ INFO ] Log located at: %WINDIR%\Logs\CBS\CBS.log
    call :PAUSE_RET & goto :SUB_REPAIR
)
echo.
%PS% "try { $recentLogs = Get-Content -LiteralPath ($env:WINDIR + '\Logs\CBS\CBS.log') -Tail !LOG_DIFF! -ErrorAction Stop; if ($recentLogs -match 'Cannot repair member file') { Write-Host '    [ ERROR ] CRITICAL: SFC found corruptions it could not automatically fix.' -ForegroundColor Red; Write-Host '    [ INFO ] Please run DISM Deep Image Repair (Option 4) to repair the core image.' -ForegroundColor Gray; exit 2 } elseif ($recentLogs -match 'Repairing corrupted file') { Write-Host '    [ STATUS ] SUCCESS: SFC found corrupt files and successfully repaired them.' -ForegroundColor DarkYellow; exit 1 } elseif ([int]$env:SFC_ERR -ne 0) { Write-Host ('    [ ERROR ] FAILED: SFC failed to start or complete (Exit Code: ' + $env:SFC_ERR + ').') -ForegroundColor Red; exit 3 } else { Write-Host '    [ STATUS ] SUCCESS: SFC Scan complete. No integrity violations found.' -ForegroundColor Green; exit 0 } } catch { if ([int]$env:SFC_ERR -ne 0) { Write-Host '    [ ERROR ] FAILED: SFC encountered an error. Check CBS.log manually.' -ForegroundColor Red; Write-Host '    [ WARNING ] Log file is locked or inaccessible.' -ForegroundColor DarkYellow; exit 3 } else { Write-Host '    [ STATUS ] SUCCESS: SFC Scan complete.' -ForegroundColor Green; Write-Host '    [ WARNING ] Log file locked. Could not read repair details.' -ForegroundColor DarkYellow; exit 0 } }"
set "SFC_RES=!errorlevel!"
if !SFC_RES! equ 0 call :LOG "SUCCESS" "REPAIR" "SFC scan completed. No integrity violations found."
if !SFC_RES! equ 1 call :LOG "SUCCESS" "REPAIR" "SFC scan found and successfully repaired corrupted files."
if !SFC_RES! equ 2 call :LOG "ERROR" "REPAIR" "SFC found unrepairable corruption in CBS.log (Exit Code: !SFC_ERR!)."
if !SFC_RES! geq 3 call :LOG "ERROR" "REPAIR" "SFC failed to start or complete (Exit Code: !SFC_ERR!)."
call :PAUSE_RET & goto :SUB_REPAIR

:FUNC_DISM_CHECK
cls & echo.
call :LOG "PROCESS" "REPAIR" "Initiating DISM Quick Image Check (/CheckHealth)..."
echo %M2%[ PROCESS ] Initiating DISM Quick Image Check (/CheckHealth)...
call :DISM_EVAL "-CheckHealth" "Quick Check"
call :PAUSE_RET & goto :SUB_REPAIR

:FUNC_DISM_SCAN
cls & echo.
call :LOG "PROCESS" "REPAIR" "Initiating DISM Deep Image Scan (/ScanHealth)..."
echo %M2%[ PROCESS ] Initiating DISM Deep Image Scan (/ScanHealth)...
echo %M2%[ INFO ] This will take several minutes. A progress bar will appear soon...
timeout /t 2 >nul
call :DISM_EVAL "-ScanHealth" "Deep Scan"
call :PAUSE_RET & goto :SUB_REPAIR

:FUNC_DISM_RESTORE
cls & echo.
call :CHECK_FREE_SPACE
if !errorlevel! neq 0 (echo. & call :LOG "WARNING" "REPAIR" "DISM Restore aborted due to low disk space." & timeout /t 2 >nul & goto :SUB_REPAIR)
call :LOG "PROCESS" "REPAIR" "Initiating DISM Deep Image Repair (/RestoreHealth)..."
echo %M2%[ PROCESS ] Initiating DISM Deep Image Repair (/RestoreHealth)...
dism /online /cleanup-image /restorehealth
set "DISM_ERR=!errorlevel!"
echo.
call :EVAL_STATUS !DISM_ERR! "REPAIR" "DISM failed to repair the image (Exit Code: !DISM_ERR!)." "DISM successfully repaired the component store image."
call :PAUSE_RET & goto :SUB_REPAIR

:: --- Network Modules ---
:FUNC_DNS_DISPLAY
cls & echo.
call :LOG "INFO" "NETWORK" "Displayed current DNS Resolver Cache to user."
echo %M2%[ PROCESS ] Retrieving current DNS Resolver Cache...
echo          -------------------------------------------------------------------------------- & echo.
ipconfig /displaydns | more
echo. & echo          -------------------------------------------------------------------------------- & echo.
echo %M2%[ STATUS ] End of DNS Cache.
call :PAUSE_RET "Menu" & goto :SUB_NET_GEN

:FUNC_DNS_FLUSH
call :RUN "NETWORK" "Flushing DNS Cache" "DNS Cache successfully flushed." "Failed to flush DNS cache." "ipconfig /flushdns"
goto :SUB_NET_GEN

:FUNC_ARP_DISPLAY
cls & echo.
call :LOG "INFO" "NETWORK" "Displayed current ARP Cache to user."
echo %M2%[ PROCESS ] Retrieving current ARP Cache (Address Resolution Protocol)...
echo          -------------------------------------------------------------------------------- & echo.
arp -a
echo. & echo          -------------------------------------------------------------------------------- & echo.
echo %M2%[ STATUS ] End of ARP Cache.
call :PAUSE_RET "Menu" & goto :SUB_NET_GEN

:FUNC_ARP_CLEAR
call :RUN "NETWORK" "Purging ARP Cache (Force re-mapping of local MAC addresses)" "ARP Cache successfully cleared." "Failed to clear ARP cache." "arp -d *"
goto :SUB_NET_GEN

:FUNC_IP_RELEASE
cls & call :PRINT_HEADER & echo.
echo %M2%[ WARNING ] THIS WILL DROP YOUR CURRENT DHCP IP LEASE.
echo %M2%[ INFO ] Ethernet will stay offline. Wi-Fi may auto-reconnect.
echo %M2%[ ACTION ] Use Option 2 (Renew IP) to manually restore connection.
call :ASK_CONFIRM "Proceed with IP Release?"
if !errorlevel! neq 0 goto :SUB_NET_ADV
call :RUN "NETWORK" "Releasing current IP Address assignments" "IP addresses released for all active adapters." "Failed to release IP address. Check adapter status." "ipconfig /release"
goto :SUB_NET_ADV

:FUNC_IP_RENEW
cls & call :PRINT_HEADER & echo.
echo %M2%[ INFO ] Your connection will be restored once the DHCP server responds.
call :ASK_CONFIRM "Proceed with IP Renewal?"
if !errorlevel! neq 0 goto :SUB_NET_ADV
call :RUN "NETWORK" "Renewing IP Address assignments (This may take a few seconds)" "IP renewal request dispatched to DHCP server." "Failed to renew IP address. Check network connection." "ipconfig /renew"
goto :SUB_NET_ADV

:FUNC_TCP_RESET
call :NET_STACK_RESET "TCP/IP" "TCP/IP STACK TO FACTORY DEFAULTS" "This can fix persistent connection issues but clears custom settings." "netsh int ip reset"
goto :SUB_NET_ADV

:FUNC_WINSOCK_RESET
call :NET_STACK_RESET "Winsock" "WINSOCK CATALOGUE TO A CLEAN STATE" "This is the #1 fix for No Internet issues when Wi-Fi is connected." "netsh winsock reset"
goto :SUB_NET_ADV

:NET_STACK_RESET
cls & echo.
echo %M2%[ WARNING ] THIS WILL RESET THE %~2.
echo %M2%[ INFO ] %~3
echo %M2%[ INFO ] Your config will be backed up to: %ProgramData%\Primus\Backups\NetConfig\
echo.
call :ASK_CONFIRM "Proceed with %~1 Reset?" "NETWORK" "User cancelled %~1 Reset."
if !errorlevel! neq 0 exit /b
echo.
call :LOG "PROCESS" "NETWORK" "Executing netsh %~1 reset..."
echo %M2%[ PROCESS ] Exporting network configuration...
call :GET_TIMESTAMP
set "NET_DIR=%ProgramData%\Primus\Backups\NetConfig" & if not exist "!NET_DIR!" mkdir "!NET_DIR!" >nul 2>&1
if not exist "!NET_DIR!" set "NET_DIR=%TEMP%"
ipconfig /all > "!NET_DIR!\Primus_NetConfig_!NOW_TIME!.txt"
echo %M2%[ PROCESS ] Resetting %~1...
set "NET_OUT=!NET_DIR!\Primus_NetReset_!NOW_TIME!.txt"
%~4 > "!NET_OUT!" 2>&1
set "NET_ERR=!errorlevel!"
if /i "%~1"=="TCP/IP" if !NET_ERR! equ 1 (
    set "NET_LINES=0"
    for /f "usebackq delims=" %%L in ("!NET_OUT!") do set /a NET_LINES+=1
    if !NET_LINES! geq 5 (
        set "NET_ERR=0"
        echo %M2%[ INFO ] Note: Windows-protected NSI subkey skipped ^(normal on Win10/11^).
        call :LOG "INFO" "NETWORK" "netsh int ip reset exited with code 1 on OS-protected NSI subkey (!NET_LINES! reset lines saved to !NET_OUT!)."
    )
)
call :EVAL_STATUS !NET_ERR! "NETWORK" "%~1 Reset failed (Exit Code: !NET_ERR!)." "%~1 Reset complete. A system REBOOT is required."
echo.
if !NET_ERR! equ 0 (call :ASK_REBOOT "%~1 Reset") else (call :PAUSE_RET)
exit /b

:: --- DNS Management Engine ---
:APPLY_DNS
:: Usage: call :APPLY_DNS "Provider Name" "IPv4_1,IPv4_2|DHCP" "IPv6_1,IPv6_2"
cls & call :PRINT_HEADER & echo.
set "DNS_NAME=%~1"
set "DNS_V4=%~2"
set "DNS_V6=%~3"
call :LOG "PROCESS" "NETWORK" "Configuring !DNS_NAME! on active primary adapters..."
echo %M2%[ PROCESS ] Applying !DNS_NAME! to active network adapters (IPv4 ^& IPv6)...
%PS% "try { $adapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up'); if ($adapters.Count -eq 0) { $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Hyper-V|WSL|Loopback|VPN|WireGuard|Tailscale|TAP-|TUN|VirtualBox|VMware' }) }; if ($adapters.Count -eq 0) { exit 2 }; foreach ($a in $adapters) { if ($env:DNS_V4 -eq 'DHCP') { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction Stop } else { $v4 = @($env:DNS_V4.Split(',') | Where-Object { $_ }); Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $v4 -ErrorAction Stop; $v6 = @($env:DNS_V6.Split(',') | Where-Object { $_ }); if ($v6.Count -gt 0) { try { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $v6 -ErrorAction Stop } catch {} } } } } catch { exit 1 }" >nul 2>&1
set "DNS_ERR=!errorlevel!"
if !DNS_ERR! equ 0 ipconfig /flushdns >nul 2>&1
if !DNS_ERR! equ 2 (
    echo %M2%[ WARNING ] No active physical network adapters found.
    call :LOG "WARNING" "NETWORK" "Skipped !DNS_NAME!: no active physical network adapters detected."
) else (
    call :EVAL_STATUS !DNS_ERR! "NETWORK" "Failed to apply !DNS_NAME!." "Active adapters configured for !DNS_NAME! (IPv4 & IPv6)."
)
call :PAUSE_RET & exit /b

:: --- Network Tweaks ---
:FUNC_TWEAK_QOS
call :PROMPT_TOGGLE "QOS RESERVED BANDWIDTH" "Remove QoS Reserve (100%%%% Bandwidth Available)" "Restore QoS Reserve (Windows Default 80/20 Split)" "RETURN TO TWEAKS MENU" "By default, Windows reserves 20%%%% of bandwidth for QoS priorities." "This tweak removes that limit, granting 100%%%% availability to apps."
if !errorlevel! equ 0 goto :SUB_NET_TWEAKS
set "Q_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
set "REG_CAT=NETWORK"
if "!Q_STATE!"=="1" (
    set "S_MSG=disabled (100%% bandwidth unreserved)"
    call :REG_ENGINE "QoS Bandwidth Reserve" "ADD" "HKLM\SOFTWARE\Policies\Microsoft\Windows\Psched" "NonBestEffortLimit" "REG_DWORD" "0" "0x0"
) else (
    set "S_MSG=restored to default 80/20 split"
    call :REG_ENGINE "QoS Bandwidth Reserve" "DEL" "HKLM\SOFTWARE\Policies\Microsoft\Windows\Psched" "NonBestEffortLimit"
)
goto :SUB_NET_TWEAKS

:FUNC_TWEAK_THROTTLE
call :PROMPT_TOGGLE "NETWORK THROTTLING INDEX" "Disable Throttling (Maximum Throughput / Gaming)" "Enable Throttling  (Windows Default - 10 packets/ms)" "RETURN TO TWEAKS MENU" "Disabling throttling stops Windows from capping non-media packets" "when games, Discord, or media streams run simultaneously."
if !errorlevel! equ 0 goto :SUB_NET_TWEAKS
set "T_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
set "REG_CAT=NETWORK"
if "!T_STATE!"=="1" (
    set "S_MSG=disabled"
    reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" /v "SystemResponsiveness" /t REG_DWORD /d 10 /f >nul 2>&1
    call :REG_ENGINE "Network Throttling" "ADD" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex" "REG_DWORD" "4294967295" "0xffffffff"
) else (
    set "S_MSG=restored"
    reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" /v "SystemResponsiveness" /t REG_DWORD /d 20 /f >nul 2>&1
    call :REG_ENGINE "Network Throttling" "ADD" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex" "REG_DWORD" "10" "0xa"
)
goto :SUB_NET_TWEAKS

:FUNC_TWEAK_RSC
call :PROMPT_TOGGLE "RECEIVE SEGMENT COALESCING (RSC)" "Disable RSC (Lowest Latency / Gaming)" "Enable RSC  (Windows Default / Throughput)" "RETURN TO TWEAKS MENU" "RSC merges incoming packets. Disabling it reduces packet delay" "for competitive gaming, but may slightly lower raw throughput."
if !errorlevel! equ 0 goto :SUB_NET_TWEAKS
set "R_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
if "!R_STATE!"=="1" (
    call :LOG "PROCESS" "NETWORK" "Disabling RSC globally..."
    echo %M2%[ PROCESS ] Disabling Receive Segment Coalescing...
    netsh int tcp set global rsc=disabled >nul 2>&1
    call :EVAL_STATUS !errorlevel! "NETWORK" "Failed to disable RSC." "RSC successfully disabled globally."
) else (
    call :LOG "PROCESS" "NETWORK" "Enabling RSC globally..."
    echo %M2%[ PROCESS ] Restoring Receive Segment Coalescing...
    netsh int tcp set global rsc=default >nul 2>&1
    call :EVAL_STATUS !errorlevel! "NETWORK" "Failed to restore RSC." "RSC successfully restored to default."
)
call :PAUSE_RET & goto :SUB_NET_TWEAKS

:FUNC_TWEAK_NAGLE
call :PROMPT_TOGGLE "NAGLE'S ALGORITHM (TCP DELAY)" "Disable Nagle's Algorithm (Lowest Latency / Gaming)" "Enable Nagle's Algorithm  (Windows Default / Balanced)" "RETURN TO TWEAKS MENU" "WARNING: Disabling Nagle reduces packet latency in multiplayer games," "but may slightly reduce bulk transfer efficiency. Reboot required."
if !errorlevel! equ 0 goto :SUB_NET_TWEAKS
set "N_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
if "!N_STATE!"=="1" (
    call :LOG "PROCESS" "NETWORK" "Disabling Nagle's Algorithm on active network interfaces..."
    echo %M2%[ PROCESS ] Injecting TcpAckFrequency and TCPNoDelay across active adapters...
    %PS% "$updated=0; $adapters = Get-NetAdapter | Where-Object Status -eq 'Up'; foreach ($a in $adapters) { $p = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + $a.InterfaceGuid; if (Test-Path $p) { Set-ItemProperty -Path $p -Name 'TcpAckFrequency' -Value 1 -Type DWord -ErrorAction SilentlyContinue; Set-ItemProperty -Path $p -Name 'TCPNoDelay' -Value 1 -Type DWord -ErrorAction SilentlyContinue; $updated++ } }; if ($updated -eq 0) { exit 1 }" >nul 2>&1
    call :EVAL_STATUS !errorlevel! "NETWORK" "No active network interface registry keys found to update." "Nagle's Algorithm disabled for active adapters (Reboot required to apply)."
) else (
    call :LOG "PROCESS" "NETWORK" "Restoring default Nagle's Algorithm settings..."
    echo %M2%[ PROCESS ] Removing TCP latency override keys...
    %PS% "$adapters = Get-NetAdapter; foreach ($a in $adapters) { $p = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + $a.InterfaceGuid; if (Test-Path $p) { Remove-ItemProperty -Path $p -Name 'TcpAckFrequency' -ErrorAction SilentlyContinue; Remove-ItemProperty -Path $p -Name 'TCPNoDelay' -ErrorAction SilentlyContinue } }" >nul 2>&1
    call :EVAL_STATUS !errorlevel! "NETWORK" "Failed to restore Nagle's Algorithm settings." "Nagle's Algorithm restored to Windows defaults (Reboot required to apply)."
)
call :PAUSE_RET & goto :SUB_NET_TWEAKS

:FUNC_TWEAK_NETBIOS
call :PROMPT_TOGGLE "NETBIOS OVER TCP/IP" "Disable NetBIOS (Security / Less Broadcast Noise)" "Restore NetBIOS (Windows Default / DHCP)" "RETURN TO TWEAKS MENU" "WARNING: Disabling NetBIOS protects against local network spoofing," "but may break legacy SMBv1/older local file sharing. Reboot required."
if !errorlevel! equ 0 goto :SUB_NET_TWEAKS
set "NB_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
if "!NB_STATE!"=="1" (set "NB_VAL=2" & set "NB_ACT=Disabling" & set "NB_RES=disabled") else (set "NB_VAL=0" & set "NB_ACT=Restoring" & set "NB_RES=restored to default")
call :LOG "PROCESS" "NETWORK" "!NB_ACT! NetBIOS globally..."
echo %M2%[ PROCESS ] !NB_ACT! NetBIOS over TCP/IP...
%PS% "try { Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces' -ErrorAction Stop | Set-ItemProperty -Name 'NetbiosOptions' -Value !NB_VAL! -ErrorAction Stop } catch { exit 1 }" >nul 2>&1
call :EVAL_STATUS !errorlevel! "NETWORK" "Failed to update NetBIOS on network adapters." "NetBIOS !NB_RES! on network adapters (Reboot required to apply)."
call :PAUSE_RET & goto :SUB_NET_TWEAKS

:FUNC_TWEAK_LLMNR
call :PROMPT_TOGGLE "LLMNR BROADCAST RESOLUTION" "Disable LLMNR (Security / Stop Broadcast Noise)" "Restore LLMNR (Windows Default)" "RETURN TO TWEAKS MENU" "LLMNR broadcasts across your local network when DNS fails." "Disabling it stops broadcast noise and protects against spoofing."
if !errorlevel! equ 0 goto :SUB_NET_TWEAKS
set "LL_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
set "REG_CAT=NETWORK"
if "!LL_STATE!"=="1" (
    set "S_MSG=disabled"
    call :REG_ENGINE "LLMNR Broadcast" "ADD" "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" "EnableMulticast" "REG_DWORD" "0" "0x0"
) else (
    set "S_MSG=restored to default"
    call :REG_ENGINE "LLMNR Broadcast" "DEL" "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" "EnableMulticast"
)
goto :SUB_NET_TWEAKS

:: --- Storage & Memory Modules ---
:FUNC_TRIM_SSD
cls & echo.
echo %M2%[ INFO ] This will send the TRIM command to all connected Solid State Drives.
call :ASK_CONFIRM "Proceed with SSD Trim?"
if !errorlevel! neq 0 goto :SUB_STORAGE
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating TRIM on all connected SSDs..."
echo %M2%[ PROCESS ] Identifying SSDs and sending TRIM commands...
echo %M2%[ INFO ] This may take a moment depending on drive sizes...
echo. & %PS% "$vols = Get-Volume | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter }; $c = 0; foreach ($v in $vols) { try { Optimize-Volume -DriveLetter $v.DriveLetter -ReTrim -ErrorAction Stop | Out-Null; $c++ } catch {} }; if ($c -gt 0) { Write-Host '   [ STATUS ] TRIM commands completed.' -ForegroundColor Green } else { Write-Host '   [ INFO ] No standard SSDs detected or TRIM unsupported.' -ForegroundColor DarkYellow }"
call :LOG "SUCCESS" "MAINTENANCE" "SSD TRIM operations completed."
call :PAUSE_RET & goto :SUB_STORAGE

:FUNC_DEFRAG_HDD
cls & echo.
echo %M2%[ WARNING ] Defragmenting large Hard Drives (HDDs) can take several hours.
echo %M2%[ INFO ] SSDs and NVMe drives will be safely ignored during this operation.
call :ASK_CONFIRM "Proceed with HDD Defrag?"
if !errorlevel! neq 0 goto :SUB_STORAGE
echo.
call :LOG "PROCESS" "MAINTENANCE" "Initiating Defragmentation on all connected HDDs..."
echo %M2%[ PROCESS ] Identifying physical HDDs and initiating defragmentation...
echo %M2%[ INFO ] This window will remain active until the process finishes...
echo. & %PS% "try { $hdds = @(Get-PhysicalDisk -ErrorAction Stop | Where-Object MediaType -eq 'HDD'); $vols = @(); foreach ($pd in $hdds) { $d = Get-Disk -Number $pd.DeviceId -ErrorAction SilentlyContinue; if ($d) { $vols += ($d | Get-Partition -ErrorAction SilentlyContinue | Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter }) } }; $vols = @($vols | Sort-Object DriveLetter -Unique); if ($vols.Count -gt 0) { foreach ($v in $vols) { Write-Host ('    [ PROCESS ] Defragmenting HDD Volume ' + $v.DriveLetter + ':...'); Optimize-Volume -DriveLetter $v.DriveLetter -Defrag -ErrorAction Stop | Out-Null }; Write-Host '    [ STATUS ] HDD Defragmentation completed.' -ForegroundColor Green } else { Write-Host '    [ INFO ] No physical HDDs detected.' -ForegroundColor DarkYellow } } catch { Write-Host ('    [ ERROR ] HDD Defragmentation error: ' + $_.Exception.Message) -ForegroundColor Red; exit 1 }"
set "DFG_ERR=!errorlevel!"
call :EVAL_STATUS !DFG_ERR! "MAINTENANCE" "HDD Defragmentation encountered an error." "HDD Defragmentation operations completed."
call :PAUSE_RET & goto :SUB_STORAGE

:FUNC_COMPACT_OS
call :PRINT_SUB_HEADER "COMPACT OS (SYSTEM COMPRESSION)"
echo %M0%[ PROCESS ] Querying current CompactOS state...
set "COMP_STATE=Unknown"
for /f "tokens=3" %%A in ('reg query "HKLM\SYSTEM\Setup" /v Compact 2^>nul ^| find /i "Compact"') do (
    if /i "%%A"=="0x1" set "COMP_STATE=Enabled"
    if /i "%%A"=="0x0" set "COMP_STATE=Disabled"
)
if "!COMP_STATE!"=="Unknown" (
    compact.exe /compactos:query >nul 2>&1
    set "CQ_ERR=!errorlevel!"
    if !CQ_ERR! equ 0 set "COMP_STATE=Enabled"
    if !CQ_ERR! equ 100 set "COMP_STATE=Enabled"
    if !CQ_ERR! equ 101 set "COMP_STATE=Disabled"
    if !CQ_ERR! equ 102 set "COMP_STATE=Disabled"
)
call :PROMPT_TOGGLE "COMPACT OS (STATUS: !COMP_STATE!)" "Enable System Compression (Reclaim Space)" "Disable System Compression (Windows Default)" "RETURN TO STORAGE MENU"
if !errorlevel! equ 0 goto :SUB_STORAGE
if !errorlevel! equ 1 (set "C_ARG=always" & set "C_MSG=Compressing" & set "C_LOG=enabled") else (set "C_ARG=never" & set "C_MSG=Decompressing" & set "C_LOG=disabled")
cls & call :PRINT_HEADER & echo.
echo %M2%[ INFO ] This will modify OS binaries. It may take 5-15 minutes.
call :ASK_CONFIRM "Proceed with operation?"
if !errorlevel! neq 0 goto :FUNC_COMPACT_OS
echo.
call :LOG "PROCESS" "OPTIMISATION" "!C_MSG! CompactOS..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] !C_MSG! system files... Please wait...
compact.exe /compactos:!C_ARG! >nul 2>&1
set "COMP_ERR=!errorlevel!"
call :TRACK_SPACE_END
echo.
call :EVAL_STATUS !COMP_ERR! "OPTIMISATION" "CompactOS operation failed (Exit Code: !COMP_ERR!)." "CompactOS successfully !C_LOG!."
call :PAUSE_RET & goto :SUB_STORAGE

:FUNC_HIBERNATE
call :PRINT_SUB_HEADER "HIBERNATION SPACE MANAGEMENT"
echo %M1%[1] Disable Hibernation (Reclaims Maximum Space)
echo %M1%[2] Reduced Mode (Fast Startup only, reclaims ~50%%)
echo %M1%[3] Enable Full Hibernation (Windows Default)
call :MENU_FOOTER "R" "RETURN TO STORAGE MENU"
set "hib_choice="
set /p "hib_choice=%BS%%M0%[Selection] :> "
set "H_TYPE="
if "!hib_choice!"=="1" set "H_ARG=off" & set "H_MSG=Disabling system hibernation" & set "H_LOG=disabled" & goto :HIB_EXEC
if "!hib_choice!"=="2" set "H_ARG=on" & set "H_TYPE=reduced" & set "H_MSG=Enabling Fast Startup (Reduced)" & set "H_LOG=reduced" & goto :HIB_EXEC
if "!hib_choice!"=="3" set "H_ARG=on" & set "H_TYPE=full" & set "H_MSG=Restoring full hibernation file" & set "H_LOG=restored" & goto :HIB_EXEC
if /i "!hib_choice!"=="R" goto :SUB_STORAGE
goto :FUNC_HIBERNATE

:HIB_EXEC
cls & call :PRINT_HEADER & echo.
call :LOG "PROCESS" "OPTIMISATION" "!H_MSG!..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] !H_MSG!...
powercfg /h !H_ARG! >nul 2>&1
set "HIB_ERR=!errorlevel!"
if !HIB_ERR! equ 0 if defined H_TYPE (
    powercfg /h /type !H_TYPE! >nul 2>&1
    set "HIB_ERR=!errorlevel!"
)
call :TRACK_SPACE_END
echo.
call :EVAL_STATUS !HIB_ERR! "OPTIMISATION" "Hibernation configuration failed (Exit Code: !HIB_ERR!). Hardware/BIOS may not support hibernation." "Hibernation successfully !H_LOG!."
call :PAUSE_RET & goto :SUB_STORAGE

:FUNC_RESERVED_STORAGE
:: OS Build Guard (Requires Windows 10 1903 / Build 18362+)
set "RES_SUPPORTED=1"
if "!OS_BUILD!"=="Unknown" set "RES_SUPPORTED=0"
echo(!OS_BUILD!| findstr /r "^[0-9][0-9]*$" >nul
if !errorlevel! neq 0 set "RES_SUPPORTED=0"
if !RES_SUPPORTED! equ 1 if !OS_BUILD! lss 18362 set "RES_SUPPORTED=0"
if !RES_SUPPORTED! equ 0 (
    call :PRINT_SUB_HEADER "WINDOWS RESERVED STORAGE"
    echo %M0%[ WARNING ] Reserved Storage management is not supported on this OS.
    echo %M0%[ INFO ] Requires Windows 10 Version 1903 ^(Build 18362^) or later.
    echo %M0%[ INFO ] Your Current Build: !OS_BUILD!
    call :LOG "WARNING" "OPTIMISATION" "Reserved Storage menu blocked (Unsupported OS Build: !OS_BUILD!)."
    call :MENU_FOOTER "R" "RETURN TO STORAGE MENU"
    pause >nul & goto :SUB_STORAGE
)
call :PROMPT_TOGGLE "WINDOWS RESERVED STORAGE" "Disable Reserved Storage (Reclaims ~7GB Space)" "Enable Reserved Storage  (Windows Default)" "RETURN TO STORAGE MENU"
if !errorlevel! equ 0 goto :SUB_STORAGE
if !errorlevel! equ 1 (set "R_STATE=Disabled" & set "R_LOG=disabled") else (set "R_STATE=Enabled" & set "R_LOG=restored")
cls & call :PRINT_HEADER & echo.
call :LOG "PROCESS" "OPTIMISATION" "Setting Reserved Storage to !R_STATE!..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Modifying DISM Reserved Storage State (!R_STATE!)...
dism /online /Set-ReservedStorageState /State:!R_STATE! >nul 2>&1
set "RES_ERR=!errorlevel!"
call :TRACK_SPACE_END
echo.
if !RES_ERR! equ 0 (call :LOG "SUCCESS" "OPTIMISATION" "Reserved Storage !R_LOG!.") else (echo %M2%[ WARNING ] Feature may not be supported on your exact OS build. & call :LOG "WARNING" "OPTIMISATION" "Reserved Storage toggle failed or unsupported.")
call :PAUSE_RET & goto :SUB_STORAGE

:FUNC_VSS_LIMIT
call :PRINT_SUB_HEADER "SHADOW COPY STORAGE CAPPING"
echo %M1%[1] Cap at 5 GB   (Low Usage / Minimal History)
echo %M1%[2] Cap at 10 GB  (Standard Usage)
echo %M1%[3] Cap at 15 GB  (Moderate Usage)
echo %M1%[4] Cap at 20 GB  (Heavy Usage / Deep History)
call :MENU_FOOTER "R" "RETURN TO STORAGE MENU"
set "vss_choice="
set /p "vss_choice=%BS%%M0%[Selection] :> "
if "!vss_choice!"=="1" set "VSS_CAP=5GB" & goto :VSS_APPLY
if "!vss_choice!"=="2" set "VSS_CAP=10GB" & goto :VSS_APPLY
if "!vss_choice!"=="3" set "VSS_CAP=15GB" & goto :VSS_APPLY
if "!vss_choice!"=="4" set "VSS_CAP=20GB" & goto :VSS_APPLY
if /i "!vss_choice!"=="R" goto :SUB_STORAGE
goto :FUNC_VSS_LIMIT

:VSS_APPLY
cls & echo.
echo %M0%-- SHADOW COPY STORAGE CAPPING -------------------------------------------------
echo.
echo %M2%[ WARNING ] CAPPING SHADOW STORAGE AT !VSS_CAP! WILL PERMANENTLY DELETE OLDER
echo %M2%[ WARNING ] SYSTEM RESTORE POINTS IF CURRENT SHADOW USAGE EXCEEDS !VSS_CAP!.
echo.
call :ASK_CONFIRM "Cap Shadow Copy Storage at !VSS_CAP!?"
if !errorlevel! neq 0 goto :FUNC_VSS_LIMIT
echo.
call :LOG "PROCESS" "OPTIMISATION" "Capping Shadow Copy Storage at !VSS_CAP!..."
call :TRACK_SPACE_START
echo %M2%[ PROCESS ] Ensuring VSS service is running...
call :SVC_ENGINE "vss" "START"
echo %M2%[ PROCESS ] Resizing Shadow Storage on %SystemDrive% to !VSS_CAP!...
vssadmin resize shadowstorage /for=%SystemDrive% /on=%SystemDrive% /maxsize=!VSS_CAP! >nul 2>&1
set "VSS_ERR=!errorlevel!"
if !VSS_ERR! neq 0 (
    vssadmin add shadowstorage /for=%SystemDrive% /on=%SystemDrive% /maxsize=!VSS_CAP! >nul 2>&1
    set "VSS_ERR=!errorlevel!"
)
call :TRACK_SPACE_END
echo.
call :EVAL_STATUS !VSS_ERR! "OPTIMISATION" "Failed to cap Shadow Copy storage (Exit Code: !VSS_ERR!)." "Shadow Copy storage successfully capped at !VSS_CAP!."
call :PAUSE_RET & goto :SUB_STORAGE

:FUNC_MEM_ANALYSE
cls & echo. & call :LOG "PROCESS" "OPTIMISATION" "Analysing memory (Grouped)..."
echo %M2%[ PROCESS ] Scanning active processes and grouping by application...
echo. & echo %M0%PROCESS NAME                 MEMORY (MB)         INSTANCES
echo %M0%---------------------------------------------------------------
%PS% "gps | group ProcessName | %% {[PSCustomObject]@{N=$_.Name;M=($_.Group|measure WorkingSet64 -s).Sum;C=$_.Count}} | sort M -des | select -f 10 | %% {$n=$_.N; if($n.Length -gt 22){$n=$n.SubString(0,19)+'...'}; '{0}{1,-25} {2,12:N2} {3,14}' -f $env:M0,$n,($_.M/1MB),$_.C}"
echo %M0%---------------------------------------------------------------
echo. & echo %M2%[ STATUS ] Memory analysis complete.
call :PAUSE_RET & goto :SUB_MEMORY

:FUNC_MEM_CLIPBOARD
call :RUN "OPTIMISATION" "Emptying system clipboard contents" "System clipboard successfully cleared." "Failed to clear clipboard." "%PS% Set-Clipboard -Value $null"
goto :SUB_MEMORY

:FUNC_MEM_DUMP
cls & echo.
echo %M2%[ INFO ] This will forcefully flush the Standby RAM Cache.
echo %M2%[ INFO ] This reclaims "Cached" memory without closing active programs.
call :ASK_CONFIRM "Proceed with Memory Dump?"
if !errorlevel! neq 0 goto :SUB_MEMORY
echo.
call :LOG "PROCESS" "OPTIMISATION" "Initiating Standby RAM Cache flush..."
echo %M2%[ PROCESS ] Injecting native API token privileges...
echo %M2%[ PROCESS ] Flushing SystemMemoryListInformation (Standby List)...
%PS% "try { $c='using System;using System.Runtime.InteropServices;public class MemFlush{[DllImport(\"advapi32.dll\",SetLastError=true)]internal static extern bool OpenProcessToken(IntPtr ProcessHandle,uint DesiredAccess,out IntPtr TokenHandle);[DllImport(\"advapi32.dll\",SetLastError=true,CharSet=CharSet.Auto)]internal static extern bool LookupPrivilegeValue(string lpSystemName,string lpName,out long lpLuid);[DllImport(\"advapi32.dll\",SetLastError=true)]internal static extern bool AdjustTokenPrivileges(IntPtr TokenHandle,bool DisableAllPrivileges,ref TOKEN_PRIVILEGES NewState,uint BufferLength,IntPtr PreviousState,IntPtr ReturnLength);[DllImport(\"kernel32.dll\",SetLastError=true)]internal static extern bool CloseHandle(IntPtr hObject);[DllImport(\"ntdll.dll\")]internal static extern uint NtSetSystemInformation(int InfoClass,IntPtr Info,int Length);[StructLayout(LayoutKind.Sequential,Pack=1)]internal struct TOKEN_PRIVILEGES{public int PrivilegeCount;public long Luid;public int Attributes;}public static uint ClearStandby(){IntPtr token;if(OpenProcessToken(System.Diagnostics.Process.GetCurrentProcess().Handle,0x0028,out token)==false)return 1;try{TOKEN_PRIVILEGES tp=new TOKEN_PRIVILEGES{PrivilegeCount=1,Attributes=2};if(LookupPrivilegeValue(null,\"SeProfileSingleProcessPrivilege\",out tp.Luid)==false)return 2;AdjustTokenPrivileges(token,false,ref tp,0,IntPtr.Zero,IntPtr.Zero);IntPtr info=Marshal.AllocHGlobal(4);try{Marshal.WriteInt32(info,4);return NtSetSystemInformation(80,info,4);}finally{Marshal.FreeHGlobal(info);}}finally{CloseHandle(token);}}}';Add-Type $c -ErrorAction Stop;$st=[MemFlush]::ClearStandby();if($st -ne 0){exit 1} } catch { exit 1 }" >nul 2>&1
if !errorlevel! equ 0 (echo %M2%[ STATUS ] Standby memory successfully purged. & call :LOG "SUCCESS" "OPTIMISATION" "Standby RAM Cache successfully flushed.") else (echo %M2%[ WARNING ] Standby memory flush failed or is restricted by OS policy. & call :LOG "WARNING" "OPTIMISATION" "Standby RAM Cache flush failed.")
call :PAUSE_RET & goto :SUB_MEMORY

:FUNC_MEM_FLUSH
cls & echo.
echo %M2%[ INFO ] This will force all active programs to release unused memory.
echo %M2%[ INFO ] Applications will shrink their RAM footprint immediately.
call :ASK_CONFIRM "Proceed with Active Working Set Flush?"
if !errorlevel! neq 0 goto :SUB_MEMORY
echo.
call :LOG "PROCESS" "OPTIMISATION" "Flushing Active Working Sets..."
echo %M2%[ PROCESS ] Instructing active processes to empty working sets...
%PS% "$c='using System;using System.Runtime.InteropServices;public class WorkSet{[DllImport(\"psapi.dll\")]public static extern int EmptyWorkingSet(IntPtr hwProc);}';Add-Type $c;foreach($p in Get-Process){try{[void][WorkSet]::EmptyWorkingSet($p.Handle)}catch{}}"
echo %M2%[ STATUS ] Active application memory footprints minimised.
call :LOG "SUCCESS" "OPTIMISATION" "Active Working Sets successfully flushed."
call :PAUSE_RET & goto :SUB_MEMORY

:: --- Security & Privacy Modules ---
:FUNC_MSERT_SCAN
cls & echo.
echo %M0%-- MICROSOFT SAFETY SCANNER (MSERT) --------------------------------------------
echo.
echo %M2%[ INFO ] MSERT is a standalone malware removal tool provided by Microsoft.
echo %M2%[ INFO ] It requires a fresh download every 10 days to ensure latest definitions.
echo.
call :ASK_CONFIRM "Launch Microsoft Safety Scanner?" "" "" "2"
if !errorlevel! neq 0 goto :SUB_SECURITY
echo.
call :LOG "PROCESS" "SECURITY" "Checking Microsoft Safety Scanner (MSERT) status..."
set "MSERT_DIR=%ProgramData%\Primus\Tools"
set "MSERT_EXE=!MSERT_DIR!\msert.exe"
set "DOWNLOAD_REQUIRED=1"
if not exist "!MSERT_DIR!" mkdir "!MSERT_DIR!" >nul 2>&1

:: Check if MSERT exists and evaluate expiration (9-day safety margin for Microsoft's 10-day expiry)
if exist "!MSERT_EXE!" (
    %PS% "$f=Get-Item -LiteralPath $env:MSERT_EXE; if ($f.LastWriteTime -lt (Get-Date).AddDays(-9) -or $f.Length -lt 1MB) { exit 1 } else { exit 0 }"
    if !errorlevel! equ 0 (
        set "DOWNLOAD_REQUIRED=0"
        echo %M2%[ INFO ] Valid MSERT executable found locally. Skipping download...
    ) else (
        echo %M2%[ INFO ] Local MSERT executable is expired or incomplete.
        echo %M2%[ PROCESS ] Removing expired scanner...
        del /f /q "!MSERT_EXE!" >nul 2>&1
    )
)

if !DOWNLOAD_REQUIRED! equ 1 (
    echo %M2%[ PROCESS ] Fetching the latest MSERT executable from Microsoft...
    echo %M2%[ INFO ] This is a large file ^(~150-200MB^). Please wait...
    :: Dynamic architecture detection (handles WOW64; ARM64 uses x64 build under Windows emulation)
    set "ARCH=%PROCESSOR_ARCHITECTURE%"
    if defined PROCESSOR_ARCHITEW6432 set "ARCH=%PROCESSOR_ARCHITEW6432%"
    set "MSERT_URL=https://go.microsoft.com/fwlink/?LinkId=212733"
    if /i "!ARCH!"=="AMD64" set "MSERT_URL=https://go.microsoft.com/fwlink/?LinkId=212732"
    if /i "!ARCH!"=="ARM64" set "MSERT_URL=https://go.microsoft.com/fwlink/?LinkId=212732"
    %PS% "try { $ProgressPreference='SilentlyContinue'; Invoke-WebRequest -Uri $env:MSERT_URL -OutFile $env:MSERT_EXE -UseBasicParsing -ErrorAction Stop; if ((Get-Item -LiteralPath $env:MSERT_EXE).Length -lt 1MB) { Remove-Item -LiteralPath $env:MSERT_EXE -Force -ErrorAction SilentlyContinue; exit 1 } } catch { exit 1 }"
    if !errorlevel! neq 0 (
        echo. & echo %M2%[ ERROR ] Failed to download MSERT. Check your internet connection or firewall.
        call :LOG "ERROR" "SECURITY" "MSERT automated download failed."
        call :PAUSE_RET "Menu" & goto :SUB_SECURITY
    )
    echo %M2%[ STATUS ] Download complete.
    call :LOG "SUCCESS" "SECURITY" "MSERT successfully downloaded to !MSERT_DIR!."
)

echo. & echo %M2%[ PROCESS ] Verifying Microsoft Authenticode digital signature...
%PS% "try { $sig = Get-AuthenticodeSignature -LiteralPath $env:MSERT_EXE -ErrorAction Stop; $subj = if ($sig.SignerCertificate) { $sig.SignerCertificate.Subject } else { 'None' }; if ($sig.Status -eq 'Valid' -and ($subj -match '(^|,\s*)O=Microsoft Corporation(,|$)') -and ($subj -match '(^|,\s*)CN=Microsoft\b')) { Write-Host '    [ STATUS ] Digital signature verified (Microsoft Corporation).' -ForegroundColor Green; exit 0 } else { Write-Host ('    [ ERROR ] Signature check failed (Status: ' + $sig.Status + ' | Signer: ' + $subj + ').') -ForegroundColor Red; exit 1 } } catch { Write-Host '    [ ERROR ] Unable to inspect digital signature.' -ForegroundColor Red; exit 1 }"
if !errorlevel! neq 0 (
    echo %M2%[ ERROR ] CRITICAL: Refusing to execute unverified binary. Removing file...
    del /f /q "!MSERT_EXE!" >nul 2>&1
    call :LOG "ERROR" "SECURITY" "MSERT Authenticode signature verification FAILED. Unverified binary deleted and launch aborted."
    call :PAUSE_RET "Menu" & goto :SUB_SECURITY
)
call :LOG "SUCCESS" "SECURITY" "MSERT Microsoft Authenticode signature verified."

echo. & echo %M2%[ PROCESS ] Verifying Scanner Engine Version...
for /f "delims=" %%A in ('%PS% "(Get-Item -LiteralPath $env:MSERT_EXE).VersionInfo.FileVersion"') do (
    echo %M2%[ INFO ] MSERT Engine Version: %%A
    call :LOG "INFO" "SECURITY" "MSERT Engine Version Extracted: %%A"
)
echo. & echo %M2%[ PROCESS ] Launching Microsoft Safety Scanner GUI...
call :LOG "INFO" "SECURITY" "Launched MSERT GUI for user interaction."
start "" "!MSERT_EXE!"
echo. & echo %M2%[ STATUS ] MSERT launched successfully. Follow the on-screen instructions.
call :PAUSE_RET "Menu" & goto :SUB_SECURITY

:FUNC_FIREWALL_RESET
cls & echo.
echo %M0%-- WINDOWS FIREWALL RESET ------------------------------------------------------
echo.
echo %M2%[ WARNING ] THIS WILL RESTORE THE WINDOWS FIREWALL TO FACTORY DEFAULTS.
echo %M2%[ INFO ] All custom rules and port exceptions will be permanently deleted.
echo %M2%[ INFO ] A backup will be saved to: %ProgramData%\Primus\Backups\Firewall\
echo.
call :ASK_CONFIRM "Proceed with Firewall Reset?" "" "" "2"
if !errorlevel! neq 0 goto :SUB_SECURITY
echo.
call :LOG "PROCESS" "SECURITY" "Initiating Windows Firewall Reset..."
call :GET_TIMESTAMP
set "FW_DIR=%ProgramData%\Primus\Backups\Firewall"
if not exist "!FW_DIR!" mkdir "!FW_DIR!" >nul 2>&1
echo %M2%[ PROCESS ] Exporting current firewall rules...
netsh advfirewall export "!FW_DIR!\Firewall_!NOW_TIME!.wfw" >nul 2>&1
if !errorlevel! equ 0 (
    echo %M2%[ STATUS ] Backup successfully saved.
) else (
    echo %M2%[ WARNING ] Failed to export firewall backup.
    call :LOG "WARNING" "SECURITY" "Firewall export failed."
    call :ASK_CONFIRM "Continue with reset anyway?" "" "" "2"
    if !errorlevel! neq 0 goto :SUB_SECURITY
)
echo. & echo %M2%[ PROCESS ] Restoring default Windows Firewall policy...
netsh advfirewall reset >nul 2>&1
set "FW_ERR=!errorlevel!"
echo. & call :EVAL_STATUS !FW_ERR! "SECURITY" "Failed to reset Windows Firewall." "Windows Firewall successfully restored to default settings."
call :PAUSE_RET & goto :SUB_SECURITY

:FUNC_DEFENDER_CLEAN
cls & echo.
echo %M0%-- WINDOWS DEFENDER DEEP CLEAN -------------------------------------------------
echo.
if /i "!BOOT_STATUS!"=="Safe Mode" goto :DEFENDER_SAFE_MODE

:: NORMAL BOOT PATH (Safe Mode Entry)
echo %M2%[ WARNING ] Windows Defender logs and history are protected by ELAM
echo %M2%[ WARNING ] and Tamper Protection. They cannot be deleted in Normal Boot.
echo.
echo %M2%[ CAUTION ] Before entering Safe Mode, ensure you know your account PASSWORD
echo %M2%[ CAUTION ] ^(Windows Hello PIN may not work in Safe Mode^) and have your
echo %M2%[ CAUTION ] BitLocker Recovery Key handy if BitLocker is enabled.
echo.
echo %M2%[ INFO ] Primus can automatically configure your system to reboot into
echo %M2%[ INFO ] Safe Mode to safely bypass these locks and perform the clean.
echo.
call :ASK_CONFIRM "Configure Safe Mode and Restart now?" "" "" "2"
if !errorlevel! neq 0 goto :SUB_SECURITY
echo.
call :LOG "PROCESS" "SECURITY" "Checking BitLocker protection status before Safe Mode reboot..."
echo %M2%[ PROCESS ] Checking BitLocker status on %SystemDrive%...
set "BL_ON=0"
set "BL_SUSPENDED=0"
%PS% "$on=$false; try { $v=Get-CimInstance -Namespace root\CIMV2\Security\MicrosoftVolumeEncryption -ClassName Win32_EncryptableVolume -Filter ('DriveLetter=''' + $env:SystemDrive + '''') -ErrorAction Stop; if ($v) { $st=(Invoke-CimMethod -InputObject $v -MethodName GetProtectionStatus -ErrorAction Stop).ProtectionStatus; if ($st -eq 1) { $on=$true } } } catch { try { if ((Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop).ProtectionStatus -eq 'On') { $on=$true } } catch {} }; if ($on) { exit 2 } else { exit 0 }" >nul 2>&1
if !errorlevel! equ 2 set "BL_ON=1"
if "!BL_ON!"=="1" (
    echo %M2%[ INFO ] BitLocker Protection is ON. Suspending for 1 reboot to prevent Recovery lock...
    call :LOG "INFO" "SECURITY" "BitLocker detected ON on %SystemDrive%. Suspending protectors for 1 reboot."
    manage-bde -protectors -disable %SystemDrive% -RebootCount 1 >nul 2>&1
    if !errorlevel! neq 0 %PS% "try { Suspend-BitLocker -MountPoint $env:SystemDrive -RebootCount 1 -ErrorAction Stop | Out-Null; exit 0 } catch { exit 1 }" >nul 2>&1
    if !errorlevel! neq 0 (
        echo %M2%[ ERROR ] Failed to suspend BitLocker on %SystemDrive%. Aborting Safe Mode reboot to prevent lockout.
        echo %M2%[ INFO ] Suspend BitLocker manually or ensure your 48-digit Recovery Key is backed up first.
        call :LOG "ERROR" "SECURITY" "Failed to suspend BitLocker on %SystemDrive%. Safe Mode reboot aborted."
        call :PAUSE_RET & goto :SUB_SECURITY
    )
    set "BL_SUSPENDED=1"
    echo %M2%[ STATUS ] BitLocker temporarily suspended ^(will auto-resume on normal boot^).
)
call :LOG "PROCESS" "SECURITY" "Configuring BCD for Safe Mode reboot..."
echo %M2%[ PROCESS ] Setting BCD safeboot flag...
bcdedit /set {current} safeboot minimal >nul 2>&1
if !errorlevel! neq 0 (
    echo %M2%[ ERROR ] Failed to configure Safe Mode. Your Boot Configuration Data ^(BCD^) may be locked.
    if "!BL_SUSPENDED!"=="1" manage-bde -protectors -enable %SystemDrive% >nul 2>&1
    call :PAUSE_RET & goto :SUB_SECURITY
)
call :LOG "INFO" "SECURITY" "System rebooting into Safe Mode for Defender cleanup."
echo %M2%[ STATUS ] System will now restart. Please re-run Primus after booting.
shutdown /r /t 5 /c "Primus: Rebooting into Safe Mode..." >nul 2>&1
set "SHUTDOWN_ERR=!errorlevel!"
if !SHUTDOWN_ERR! neq 0 (
    echo %M2%[ ERROR ] Reboot command failed ^(Exit Code: !SHUTDOWN_ERR!^).
    echo %M2%[ PROCESS ] Reverting Safe Mode boot configuration...
    bcdedit /deletevalue {current} safeboot >nul 2>&1
    if "!BL_SUSPENDED!"=="1" manage-bde -protectors -enable %SystemDrive% >nul 2>&1
    call :LOG "ERROR" "SECURITY" "Shutdown blocked (Code: !SHUTDOWN_ERR!). Safe Mode flag and BitLocker state restored."
    call :PAUSE_RET & goto :SUB_SECURITY
)
exit

:: SAFE MODE PATH (Execution & Safe Mode Exit)
:DEFENDER_SAFE_MODE
echo %M2%[ INFO ] Safe Mode environment detected. File protection locks bypassed.
call :ASK_CONFIRM "Proceed with Deep Defender Cleanup?" "" "" "2"
if !errorlevel! neq 0 goto :SUB_SECURITY
echo.
call :LOG "PROCESS" "SECURITY" "Initiating Deep Windows Defender Cleanup..."
call :TRACK_SPACE_START "%ProgramData%\Microsoft\Windows Defender\Scans\History\Service|%ProgramData%\Microsoft\Windows Defender\Scans\History\Results"
echo %M2%[ PROCESS ] Purging Defender Service History and Scan Logs...
call :PURGE_DIR "%ProgramData%\Microsoft\Windows Defender\Scans\History\Service"
call :PURGE_DIR "%ProgramData%\Microsoft\Windows Defender\Scans\History\Results"
echo %M2%[ PROCESS ] Resetting Defender Threat Signatures...
if exist "%ProgramFiles%\Windows Defender\MpCmdRun.exe" "%ProgramFiles%\Windows Defender\MpCmdRun.exe" -RemoveDefinitions -All >nul 2>&1
call :TRACK_SPACE_END
echo.
echo %M2%[ STATUS ] Windows Defender History and Signatures completely purged.
echo %M2%[ IMPORTANT ] After rebooting into Normal Windows, run Security Option [4]
echo %M2%[ IMPORTANT ] ^(Force Signature Update^) to re-download threat definitions.
call :LOG "SUCCESS" "SECURITY" "Defender deep clean successfully executed in Safe Mode."
echo.
echo %M2%[ INFO ] Your system is currently configured to always boot into Safe Mode.
call :ASK_CONFIRM "Remove Safe Mode flag and restart into Normal Windows?" "SILENT"
if !errorlevel! equ 0 (
    echo. & echo %M2%[ PROCESS ] Restoring normal boot sequence...
    bcdedit /deletevalue {current} safeboot >nul 2>&1
    if !errorlevel! neq 0 (
        echo %M2%[ ERROR ] Failed to remove Safe Mode flag. Reboot aborted to prevent loop.
        echo %M2%[ FIX ] Press Win+R, type "msconfig", go to the Boot tab, and uncheck "Safe boot".
        call :LOG "ERROR" "SECURITY" "Failed to delete BCD safeboot value. Reboot aborted."
    ) else (
        call :LOG "INFO" "SECURITY" "Safe Mode flag removed. Rebooting to Normal Boot."
        shutdown /r /t 5 /c "Primus: Rebooting back to normal Windows..."
        exit
    )
) else (
    echo.
    echo %M2%[ WARNING ] Safe Mode flag remains active. You must remove it manually.
    echo %M2%[ FIX ] Press Win+R, type "msconfig", go to the Boot tab, and uncheck "Safe boot".
)
call :PAUSE_RET "Menu" & goto :SUB_SECURITY

:FUNC_DEFENDER_UPDATE
cls & echo.
echo %M0%-- FORCE DEFENDER SIGNATURE UPDATE ---------------------------------------------
echo.
echo %M2%[ INFO ] This will force Windows Defender to immediately connect to Microsoft
echo %M2%[ INFO ] servers and download the latest Security Intelligence updates.
echo.
call :ASK_CONFIRM "Force Signature Update now?" "" "" "2"
if !errorlevel! neq 0 goto :SUB_SECURITY
echo.
call :LOG "PROCESS" "SECURITY" "Initiating forced Defender signature update..."
echo %M2%[ PROCESS ] Connecting to Microsoft Update Servers...
echo %M2%[ INFO ] This may take a minute or two depending on your connection.
echo.
if exist "%ProgramFiles%\Windows Defender\MpCmdRun.exe" ("%ProgramFiles%\Windows Defender\MpCmdRun.exe" -SignatureUpdate & set "DEF_ERR=!errorlevel!") else (set "DEF_ERR=1" & echo %M2%[ ERROR ] MpCmdRun.exe not found.)
echo. & call :EVAL_STATUS !DEF_ERR! "SECURITY" "Failed to update Defender signatures (Exit Code: !DEF_ERR!)." "Windows Defender Security Intelligence successfully updated."
call :PAUSE_RET & goto :SUB_SECURITY

:: --- PRIVACY & TELEMETRY MODULES ---
:FUNC_TEL_WINDOWS
call :PROMPT_TOGGLE "WINDOWS SYSTEM TELEMETRY" "Disable Telemetry (Privacy Mode)" "Enable Telemetry  (Windows Default)" "RETURN TO PRIVACY MENU"
if !errorlevel! equ 0 goto :SUB_TELEMETRY
set "T_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
if "!T_STATE!"=="1" (
    echo %M2%[ PROCESS ] Stopping DiagTrack and dmwappush services...
    for %%S in (DiagTrack dmwappushservice) do (call :SVC_ENGINE "%%S" "STOP" & call :SVC_ENGINE "%%S" "DISABLE")
    set "S_MSG=disabled"
    call :REG_ENGINE "Windows System Telemetry" "ADD" "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" "REG_DWORD" "0" "0x0"
) else (
    echo %M2%[ PROCESS ] Restoring DiagTrack and dmwappush services...
    call :SVC_ENGINE "DiagTrack" "ENABLE" & call :SVC_ENGINE "DiagTrack" "START"
    call :SVC_ENGINE "dmwappushservice" "DELAYED" & call :SVC_ENGINE "dmwappushservice" "START"
    set "S_MSG=restored"
    call :REG_ENGINE "Windows System Telemetry" "DEL" "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry"
)
goto :SUB_TELEMETRY

:FUNC_TEL_WER
call :TOGGLE_PRIV_POLICY "ERROR REPORTING (WER)" "Error Reporting Uploads" "Windows Error Reporting" "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting" "Disabled" "1" "0x1"
goto :SUB_TELEMETRY

:FUNC_TEL_CEIP
call :PROMPT_TOGGLE "CEIP SCHEDULED TASKS" "Disable CEIP Data Collection (Privacy Mode)" "Enable CEIP Data Collection  (Windows Default)" "RETURN TO PRIVACY MENU"
if !errorlevel! equ 0 goto :SUB_TELEMETRY
set "T_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
set CEIP_TASKS="\Microsoft\Windows\Customer Experience Improvement Program\Consolidator" "\Microsoft\Windows\Customer Experience Improvement Program\BthSQM" "\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask" "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip" "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser" "\Microsoft\Windows\Application Experience\ProgramDataUpdater" "\Microsoft\Windows\Application Experience\StartupAppTask"
if "!T_STATE!"=="1" (
    echo %M2%[ PROCESS ] Disabling CEIP Tasks...
    for %%T in (!CEIP_TASKS!) do schtasks /Change /TN %%T /Disable >nul 2>&1
    set "S_MSG=disabled"
    call :REG_ENGINE "CEIP Tasks" "ADD" "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" "AITEnable" "REG_DWORD" "0" "0x0"
) else (
    echo %M2%[ PROCESS ] Enabling CEIP Tasks...
    for %%T in (!CEIP_TASKS!) do schtasks /Change /TN %%T /Enable >nul 2>&1
    set "S_MSG=restored"
    call :REG_ENGINE "CEIP Tasks" "DEL" "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" "AITEnable"
)
goto :SUB_TELEMETRY

:FUNC_TEL_TIMELINE
call :TOGGLE_PRIV_POLICY "ACTIVITY HISTORY & TIMELINE" "Activity History" "Activity History" "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" "PublishUserActivities" "0" "0x0" "HKLM\SOFTWARE\Policies\Microsoft\Windows\System|UploadUserActivities|REG_DWORD|0|DEL"
goto :SUB_TELEMETRY

:FUNC_TEL_INKING
call :PROMPT_TOGGLE "INKING & TYPING PERSONALISATION" "Disable Inking and Typing Personalisation (Privacy Mode)" "Enable Inking and Typing Personalisation  (Windows Default)" "RETURN TO PRIVACY MENU"
if !errorlevel! equ 0 goto :SUB_TELEMETRY
set "T_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
if "!T_STATE!"=="1" (
    reg add "HKCU\Software\Microsoft\InputPersonalization" /v "RestrictImplicitInkCollection" /t REG_DWORD /d 1 /f >nul 2>&1
    reg add "HKCU\Software\Microsoft\InputPersonalization" /v "RestrictImplicitTextCollection" /t REG_DWORD /d 1 /f >nul 2>&1
    set "S_MSG=disabled"
    call :REG_ENGINE "Inking and Typing Personalisation" "ADD" "HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization" "AllowInputPersonalization" "REG_DWORD" "0" "0x0"
) else (
    reg delete "HKCU\Software\Microsoft\InputPersonalization" /v "RestrictImplicitInkCollection" /f >nul 2>&1
    reg delete "HKCU\Software\Microsoft\InputPersonalization" /v "RestrictImplicitTextCollection" /f >nul 2>&1
    set "S_MSG=restored"
    call :REG_ENGINE "Inking and Typing Personalisation" "DEL" "HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization" "AllowInputPersonalization"
)
goto :SUB_TELEMETRY

:FUNC_TEL_TAILORED
call :TOGGLE_PRIV_POLICY "TAILORED EXPERIENCES" "Tailored Experiences" "Tailored Experiences" "HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableTailoredExperiencesWithWindowsData" "1" "0x1" "HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy|TailoredExperiencesWithDiagnosticDataEnabled|REG_DWORD|0|DEL"
goto :SUB_TELEMETRY

:FUNC_TEL_FEEDBACK
call :TOGGLE_PRIV_POLICY "FEEDBACK FREQUENCY & PROMPTS" "Feedback Requests" "Feedback Frequency" "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" "DoNotShowFeedbackNotifications" "1" "0x1" "HKCU\Software\Microsoft\Siuf\Rules|NumberOfSIUFInPeriod|REG_DWORD|0|DEL"
goto :SUB_TELEMETRY

:FUNC_TEL_CORTANA
call :PROMPT_TOGGLE "CORTANA & WEB SEARCH" "Disable Cortana and Web Search (Privacy Mode)" "Enable Cortana and Web Search  (Windows Default)" "RETURN TO PRIVACY MENU"
if !errorlevel! equ 0 goto :SUB_TELEMETRY
set "T_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
set "REG_NOPAUSE=1"
if "!T_STATE!"=="1" (
    echo %M2%[ PROCESS ] Disabling Cortana, Bing Search ^& Taskbar Suggestions...
    reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Search" /v "BingSearchEnabled" /t REG_DWORD /d 0 /f >nul 2>&1
    reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Search" /v "CortanaConsent" /t REG_DWORD /d 0 /f >nul 2>&1
    reg add "HKCU\Software\Policies\Microsoft\Windows\Explorer" /v "DisableSearchBoxSuggestions" /t REG_DWORD /d 1 /f >nul 2>&1
    reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" /v "DisableWebSearch" /t REG_DWORD /d 1 /f >nul 2>&1
    reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" /v "ConnectedSearchUseWeb" /t REG_DWORD /d 0 /f >nul 2>&1
    set "S_MSG=disabled"
    call :REG_ENGINE "Cortana & Web Search" "ADD" "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" "AllowCortana" "REG_DWORD" "0" "0x0"
) else (
    echo %M2%[ PROCESS ] Restoring Cortana ^& Web Search...
    reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Search" /v "BingSearchEnabled" /t REG_DWORD /d 1 /f >nul 2>&1
    reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Search" /v "CortanaConsent" /f >nul 2>&1
    reg delete "HKCU\Software\Policies\Microsoft\Windows\Explorer" /v "DisableSearchBoxSuggestions" /f >nul 2>&1
    reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" /v "DisableWebSearch" /f >nul 2>&1
    reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" /v "ConnectedSearchUseWeb" /f >nul 2>&1
    set "S_MSG=restored"
    call :REG_ENGINE "Cortana & Web Search" "DEL" "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" "AllowCortana"
)
echo %M2%[ PROCESS ] Restarting Windows Explorer to apply changes...
call :RESTART_EXPLORER
call :PAUSE_RET & goto :SUB_TELEMETRY

:FUNC_TEL_APPID
call :TOGGLE_PRIV_POLICY "APP ADVERTISING ID" "App Advertising ID" "App Advertising ID" "HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo" "DisabledByGroupPolicy" "1" "0x1" "HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo|Enabled|REG_DWORD|0|1"
goto :SUB_TELEMETRY

:FUNC_TEL_LOCATION
call :TOGGLE_PRIV_POLICY "LOCATION TRACKING SERVICES" "Location Services" "Location Tracking Services" "HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors" "DisableLocation" "1" "0x1" "HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location|Value|REG_SZ|Deny|Allow"
goto :SUB_TELEMETRY

:: -- Win UI Tweaks
:FUNC_UI_CONTEXT
call :PROMPT_TOGGLE "CLASSIC CONTEXT MENU" "Enable Classic Menu (Windows 10 Style)" "Restore Default Menu (Windows 11 Style)" "RETURN TO UI TWEAKS" "Restores the classic Windows 10 right-click context menu," "removing the need to click Show more options."
if !errorlevel! equ 0 goto :SUB_UI_TWEAKS
set "UI_ST=!errorlevel!"
cls & call :PRINT_HEADER & echo.
if "!UI_ST!"=="1" (
    call :LOG "PROCESS" "UI_TWEAKS" "Enabling classic context menu..."
    echo %M2%[ PROCESS ] Injecting classic context menu registry keys...
    reg add "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" /ve /t REG_SZ /d "" /f >nul 2>&1
    call :EVAL_STATUS !errorlevel! "UI_TWEAKS" "Failed to enable classic context menu." "Classic context menu enabled. (Restart Explorer to apply)."
) else (
    call :LOG "PROCESS" "UI_TWEAKS" "Restoring default Windows 11 context menu..."
    echo %M2%[ PROCESS ] Removing registry overrides...
    reg delete "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}" /f >nul 2>&1
    reg query "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}" >nul 2>&1
    if !errorlevel! neq 0 (set "UI_ERR=0") else (set "UI_ERR=1")
    call :EVAL_STATUS !UI_ERR! "UI_TWEAKS" "Failed to restore default context menu." "Windows 11 default context menu restored. (Restart Explorer to apply)."
)
call :PAUSE_RET & goto :SUB_UI_TWEAKS

:FUNC_UI_EXPLORER
call :PROMPT_TOGGLE "FILE EXPLORER VIEW" "Show Extensions and Hidden Files (Power User)" "Hide Extensions and Hidden Files (Windows Default)" "RETURN TO UI TWEAKS" "Forces File Explorer to always show file extensions (.exe, .txt)" "and unhides hidden files for power user visibility."
if !errorlevel! equ 0 goto :SUB_UI_TWEAKS
set "UI_ST=!errorlevel!"
cls & call :PRINT_HEADER & echo.
set "UI_ERR=0"
if "!UI_ST!"=="1" (
    call :LOG "PROCESS" "UI_TWEAKS" "Configuring Explorer to show extensions and hidden files..."
    echo %M2%[ PROCESS ] Applying advanced Explorer views...
    reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v "HideFileExt" /t REG_DWORD /d 0 /f >nul 2>&1 || set "UI_ERR=1"
    reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v "Hidden" /t REG_DWORD /d 1 /f >nul 2>&1 || set "UI_ERR=1"
    call :EVAL_STATUS !UI_ERR! "UI_TWEAKS" "Failed to apply Explorer view settings." "File extensions and hidden files are now visible. (Restart Explorer to apply)."
) else (
    call :LOG "PROCESS" "UI_TWEAKS" "Restoring Explorer view to default..."
    echo %M2%[ PROCESS ] Hiding extensions and hidden files...
    reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v "HideFileExt" /t REG_DWORD /d 1 /f >nul 2>&1 || set "UI_ERR=1"
    reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v "Hidden" /t REG_DWORD /d 2 /f >nul 2>&1 || set "UI_ERR=1"
    call :EVAL_STATUS !UI_ERR! "UI_TWEAKS" "Failed to restore Explorer view defaults." "Explorer view restored to Windows defaults. (Restart Explorer to apply)."
)
call :PAUSE_RET & goto :SUB_UI_TWEAKS

:FUNC_UI_STARTMENU
call :PROMPT_TOGGLE "START MENU RECOMMENDATIONS" "Hide Recommended Section (Clean Start Menu)" "Show Recommended Section (Windows Default)" "RETURN TO UI TWEAKS" "Disables Start Menu recommendations, tips, and recently opened files" "across both Home/Pro user settings and Enterprise/Education policies."
if !errorlevel! equ 0 goto :SUB_UI_TWEAKS
set "UI_ST=!errorlevel!"
cls & call :PRINT_HEADER & echo.
set "UI_ERR=0"
if "!UI_ST!"=="1" (
    call :LOG "PROCESS" "UI_TWEAKS" "Disabling Start Menu recommendations..."
    echo %M2%[ PROCESS ] Applying Start Menu preferences and policy...
    for %%V in (Start_IrisRecommendations Start_TrackDocs Start_TrackProgs) do (reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v "%%V" /t REG_DWORD /d 0 /f >nul 2>&1 || set "UI_ERR=1")
    reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer" /v "HideRecommendedSection" /t REG_DWORD /d 1 /f >nul 2>&1 || set "UI_ERR=1"
    call :EVAL_STATUS !UI_ERR! "UI_TWEAKS" "Failed to disable Start Menu recommendations." "Start Menu recommendations disabled. (Restart Explorer to apply)."
) else (
    call :LOG "PROCESS" "UI_TWEAKS" "Restoring Start Menu recommendations..."
    echo %M2%[ PROCESS ] Restoring Start Menu defaults...
    for %%V in (Start_IrisRecommendations Start_TrackDocs Start_TrackProgs) do (reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v "%%V" /t REG_DWORD /d 1 /f >nul 2>&1 || set "UI_ERR=1")
    reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer" /v "HideRecommendedSection" /f >nul 2>&1
    call :EVAL_STATUS !UI_ERR! "UI_TWEAKS" "Failed to restore Start Menu recommendations." "Start Menu recommendations restored to defaults. (Restart Explorer to apply)."
)
call :PAUSE_RET & goto :SUB_UI_TWEAKS

:FUNC_UI_GALLERY
call :PROMPT_TOGGLE "EXPLORER GALLERY NODE" "Remove Gallery from Navigation Pane" "Restore Gallery to Navigation Pane" "RETURN TO UI TWEAKS" "Removes the Gallery node from the left-hand navigation pane" "in File Explorer to reduce visual clutter."
if !errorlevel! equ 0 goto :SUB_UI_TWEAKS
set "UI_ST=!errorlevel!"
cls & call :PRINT_HEADER & echo.
set "UI_ERR=0"
if "!UI_ST!"=="1" (
    call :LOG "PROCESS" "UI_TWEAKS" "Removing Gallery from File Explorer..."
    echo %M2%[ PROCESS ] Applying Windows 11 Gallery CLSID overrides...
    reg add "HKCU\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}" /v "System.IsPinnedToNameSpaceTree" /t REG_DWORD /d 0 /f >nul 2>&1 || set "UI_ERR=1"
    reg add "HKCU\Software\Classes\WOW6432Node\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}" /v "System.IsPinnedToNameSpaceTree" /t REG_DWORD /d 0 /f >nul 2>&1 || set "UI_ERR=1"
    call :EVAL_STATUS !UI_ERR! "UI_TWEAKS" "Failed to remove Gallery from Navigation Pane." "Gallery removed from Navigation Pane. (Restart Explorer to apply)."
) else (
    call :LOG "PROCESS" "UI_TWEAKS" "Restoring Gallery to File Explorer..."
    echo %M2%[ PROCESS ] Removing registry overrides...
    reg delete "HKCU\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}" /f >nul 2>&1
    reg delete "HKCU\Software\Classes\WOW6432Node\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}" /f >nul 2>&1
    reg query "HKCU\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}" >nul 2>&1
    if !errorlevel! neq 0 (set "UI_ERR=0") else (set "UI_ERR=1")
    call :EVAL_STATUS !UI_ERR! "UI_TWEAKS" "Failed to restore Gallery to Navigation Pane." "Gallery restored to Navigation Pane. (Restart Explorer to apply)."
)
call :PAUSE_RET & goto :SUB_UI_TWEAKS

:FUNC_UI_RESTART
echo.
call :LOG "PROCESS" "UI_TWEAKS" "Restarting Windows Explorer shell..."
echo %M2%[ PROCESS ] Restarting Windows Explorer shell...
call :RESTART_EXPLORER
echo %M2%[ STATUS ] Shell successfully restarted. Registry changes applied.
call :PAUSE_RET & goto :SUB_UI_TWEAKS

:: --- Software & Runtimes (WINGET) --
:FUNC_WINGET_UPGRADE
call :PRINT_SUB_HEADER "GLOBAL APP UPGRADE (WINGET)"
call :REQUIRE_WINGET
if !errorlevel! neq 0 goto :SUB_WINGET_APPS
echo %M1%[1] Standard Mode       (Non-Elevated / UAC Prompts per Machine App)
echo %M1%[2] User-Scope Only     (Non-Elevated / User Apps Only, Zero UAC)
echo %M1%[3] Administrator Mode  (Elevated / Unattended in This Window)
call :MENU_FOOTER "R" "RETURN TO SOFTWARE MENU"
set "wg_mode="
set /p "wg_mode=%BS%%M0%[Selection] :> "
if "!wg_mode!"=="1" set "WG_ELEV=0" & set "WG_ARGS=--all --include-unknown --accept-package-agreements --accept-source-agreements" & set "WG_DESC=Standard Non-Elevated" & goto :WG_UPGRADE_EXEC
if "!wg_mode!"=="2" set "WG_ELEV=0" & set "WG_ARGS=--all --scope user --include-unknown --accept-package-agreements --accept-source-agreements" & set "WG_DESC=User-Scope Non-Elevated" & goto :WG_UPGRADE_EXEC
if "!wg_mode!"=="3" set "WG_ELEV=1" & set "WG_ARGS=--all --include-unknown --accept-package-agreements --accept-source-agreements" & set "WG_DESC=Elevated Administrator" & goto :WG_UPGRADE_EXEC
if /i "!wg_mode!"=="R" goto :SUB_WINGET_APPS
goto :FUNC_WINGET_UPGRADE

:WG_UPGRADE_EXEC
cls & call :PRINT_HEADER & echo.
echo %M0%-- GLOBAL APP UPGRADE ----------------------------------------------------------
echo.
echo %M2%[ INFO ] Mode: !WG_DESC!
if "!WG_ELEV!"=="0" (
    echo %M2%[ INFO ] Opens a separate non-admin Command Prompt window for live progress.
    echo %M2%[ INFO ] User-scope apps update normally without admin privileges.
) else (
    echo %M2%[ INFO ] Upgrades all eligible applications unattended with Administrator rights.
)
echo.
call :ASK_CONFIRM "Proceed with Global Upgrade?"
if !errorlevel! neq 0 goto :FUNC_WINGET_UPGRADE
echo.
call :LOG "PROCESS" "SOFTWARE" "Initiating global winget application upgrade (!WG_DESC!)..."
set "WIN_ERR="
if "!WG_ELEV!"=="1" (
    echo %M2%[ PROCESS ] Scanning for updates and applying upgrades...
    echo.
    winget upgrade !WG_ARGS!
    set "WIN_ERR=!errorlevel!"
) else (
    echo %M2%[ PROCESS ] Launching non-elevated Winget window as !INTERACTIVE_USER!...
    echo %M2%[ INFO ] Waiting for the non-admin Winget window to complete...
    set "WG_TMP=%ProgramData%\Primus\Temp"
    if not exist "!WG_TMP!" mkdir "!WG_TMP!" >nul 2>&1
    icacls "!WG_TMP!" /grant "*S-1-5-32-545:(OI)(CI)M" >nul 2>&1
    set "WG_BAT=!WG_TMP!\Primus_Winget_Run.bat"
    set "WG_RC=!WG_TMP!\Primus_Winget.rc"
    del /f /q "!WG_BAT!" "!WG_RC!" >nul 2>&1
    (
        echo @echo off
        echo title Primus - Winget App Upgrade ^(!WG_DESC!^)
        echo mode con: cols=100 lines=35
        echo color 0F
        echo echo.
        echo echo    ================================================================================
        echo echo                     PRIMUS - NON-ELEVATED WINGET APP UPGRADE
        echo echo    ================================================================================
        echo echo.
        echo echo    [ INFO ] Mode: !WG_DESC!
        echo echo    [ PROCESS ] Scanning for updates and applying upgrades...
        echo echo.
        echo winget upgrade !WG_ARGS!
        echo set "RC=%%errorlevel%%"
        echo ^> "!WG_RC!" echo %%RC%%
        echo echo.
        echo echo    ================================================================================
        echo echo    [Press any key to close and return to Primus...]
        echo pause ^>nul
        echo exit /b %%RC%%
    ) > "!WG_BAT!"
    %PS% "$t='Primus_WingetUpgrade'; $q=[char]34; try { $act=New-ScheduledTaskAction -Execute 'cmd.exe' -Argument ('/c ' + $q + $env:WG_BAT + $q); $set=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries; $u=if($env:INTERACTIVE_USER){$env:INTERACTIVE_USER}else{$env:USERNAME}; try { $pr=New-ScheduledTaskPrincipal -UserId $u -LogonType Interactive -RunLevel Limited; Register-ScheduledTask -TaskName $t -Action $act -Principal $pr -Settings $set -Force -ErrorAction Stop | Out-Null } catch { $pr=New-ScheduledTaskPrincipal -UserId ($env:USERDOMAIN + '\' + $env:USERNAME) -LogonType Interactive -RunLevel Limited; Register-ScheduledTask -TaskName $t -Action $act -Principal $pr -Settings $set -Force -ErrorAction Stop | Out-Null }; Start-ScheduledTask -TaskName $t -ErrorAction Stop; $wait=0; while($wait -lt 10 -and (Get-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue).State -ne 'Running' -and -not (Test-Path -LiteralPath $env:WG_RC)) { Start-Sleep -Milliseconds 300; $wait++ }; while((Get-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue).State -eq 'Running') { Start-Sleep -Milliseconds 500 }; exit 0 } catch { exit 1 } finally { Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction SilentlyContinue }" >nul 2>&1
    set "WG_LAUNCH_ERR=!errorlevel!"
    if !WG_LAUNCH_ERR! neq 0 (
        del /f /q "!WG_BAT!" "!WG_RC!" >nul 2>&1
        echo.
        echo %M2%[ ERROR ] Failed to launch non-elevated Winget task. Try Administrator Mode ^[3^].
        call :LOG "ERROR" "SOFTWARE" "Failed to launch non-elevated Winget scheduled task."
        call :PAUSE_RET & goto :SUB_WINGET_APPS
    )
    if exist "!WG_RC!" for /f "usebackq delims=" %%R in ("!WG_RC!") do set "WIN_ERR=%%R"
    del /f /q "!WG_BAT!" "!WG_RC!" >nul 2>&1
    if defined WIN_ERR set "WIN_ERR=!WIN_ERR: =!"
)
echo.
if not defined WIN_ERR (
    echo %M2%[ WARNING ] Non-elevated Winget window was closed before completing.
    call :LOG "WARNING" "SOFTWARE" "Non-elevated Winget window closed early before reporting an exit code."
) else if !WIN_ERR! equ 0 (
    echo %M2%[ STATUS ] All eligible applications successfully upgraded.
    call :LOG "SUCCESS" "SOFTWARE" "Global app upgrade (!WG_DESC!) completed successfully."
) else if !WIN_ERR! equ -1978335189 (
    echo %M2%[ STATUS ] No applicable updates found. All software is up to date.
    call :LOG "INFO" "SOFTWARE" "Winget scan (!WG_DESC!) found no updates available."
) else if !WIN_ERR! equ -1978335135 (
    echo %M2%[ STATUS ] All eligible software is already up to date.
    call :LOG "INFO" "SOFTWARE" "Winget scan (!WG_DESC!) reported packages already installed/up to date."
) else (
    echo %M2%[ WARNING ] Winget encountered an error or partial failure ^(Code: !WIN_ERR!^).
    echo %M2%[ INFO ] Some applications may require manual updating, elevation, or are locked.
    call :LOG "WARNING" "SOFTWARE" "Global app upgrade (!WG_DESC!) completed with errors (Exit Code: !WIN_ERR!)."
)
call :PAUSE_RET & goto :SUB_WINGET_APPS

:FUNC_WINGET_RUNTIMES
cls & echo.
echo %M0%-- INSTALL CORE RUNTIMES -------------------------------------------------------
echo.
call :REQUIRE_WINGET
if !errorlevel! neq 0 goto :SUB_WINGET_APPS
echo %M2%[ INFO ] This deploys essential runtimes required by most games and apps:
echo %M2%[ INFO ] - Microsoft Visual C++ (2015-2022 All Architectures)
echo %M2%[ INFO ] - DirectX End-User Runtime Web Installer
echo %M2%[ INFO ] - Microsoft .NET Desktop Runtime (8 and 10)
echo.
call :ASK_CONFIRM "Proceed with Installation?"
if !errorlevel! neq 0 goto :SUB_WINGET_APPS
echo.
call :LOG "PROCESS" "SOFTWARE" "Installing core system runtimes via Winget..."
set "RT_FAIL=0"
set "RT_ARCH=%PROCESSOR_ARCHITECTURE%"
if defined PROCESSOR_ARCHITEW6432 set "RT_ARCH=%PROCESSOR_ARCHITEW6432%"
set "RT_LIST=Microsoft.VCRedist.2015+.x64 Microsoft.VCRedist.2015+.x86 Microsoft.DirectX Microsoft.DotNet.DesktopRuntime.8 Microsoft.DotNet.DesktopRuntime.10"
if /i "!RT_ARCH!"=="ARM64" set "RT_LIST=Microsoft.VCRedist.2015+.arm64 !RT_LIST!"
for %%P in (!RT_LIST!) do (
    echo %M2%[ PROCESS ] Installing %%P...
    echo.
    winget install %%P -e --accept-package-agreements --accept-source-agreements
    set "PKG_ERR=!errorlevel!"
    if !PKG_ERR! neq 0 if !PKG_ERR! neq -1978335189 if !PKG_ERR! neq -1978335135 (
        set /a RT_FAIL+=1
        call :LOG "WARNING" "SOFTWARE" "Winget install returned code !PKG_ERR! for %%P."
    )
    echo.
)
if !RT_FAIL! equ 0 (
    echo %M2%[ STATUS ] Core runtimes successfully deployed ^(or already up to date^).
    call :LOG "SUCCESS" "SOFTWARE" "Core runtimes installed successfully."
) else (
    echo %M2%[ WARNING ] Completed with !RT_FAIL! package warning^(s^). Check output above or log.
    call :LOG "WARNING" "SOFTWARE" "Core runtime deployment finished with !RT_FAIL! failure(s)."
)
call :PAUSE_RET & goto :SUB_WINGET_APPS

:FUNC_WINGET_REPAIR
cls & echo.
echo %M0%-- REPAIR WINGET SOURCE --------------------------------------------------------
echo.
call :REQUIRE_WINGET
if !errorlevel! neq 0 goto :SUB_WINGET_APPS
echo %M2%[ INFO ] This resets the local Winget package manager indexes.
echo %M2%[ INFO ] Use this if Winget fails to find apps or throws source errors.
echo.
call :ASK_CONFIRM "Proceed with Winget Repair?"
if !errorlevel! neq 0 goto :SUB_WINGET_APPS
echo.
call :LOG "PROCESS" "SOFTWARE" "Initiating Winget source reset..."
set "WG_ERR=0"
echo %M2%[ PROCESS ] Resetting Winget sources to default...
winget source reset --force >nul 2>&1 || set "WG_ERR=1"
echo %M2%[ PROCESS ] Updating source repositories...
winget source update >nul 2>&1 || set "WG_ERR=1"
echo.
call :EVAL_STATUS !WG_ERR! "SOFTWARE" "Winget source repair encountered errors." "Winget package manager repaired and sources updated."
call :PAUSE_RET & goto :SUB_WINGET_APPS

:: ---------------------------------------------------------------------------
:: System Info
:: ---------------------------------------------------------------------------
:FUNC_SYSINFO
cls
call :PRINT_HEADER
echo.
echo           -- SYSTEM INFORMATION ----------------------------------------------------------
echo.
call :LOG "PROCESS" "SYSTEM" "Gathering detailed system hardware specifications..."
echo            [ PROCESS ] Interrogating WMI for hardware details...
echo.

%PS% ^
    "$cpu = ((Get-CimInstance Win32_Processor).Name -join ' | ') -replace '\s+', ' '; " ^
    "$ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1); " ^
    "$gpu = (Get-CimInstance Win32_VideoController).Name; " ^
    "$mobo = (Get-CimInstance Win32_BaseBoard).Product; " ^
    "$bios = (Get-CimInstance Win32_BIOS).SMBIOSBIOSVersion; " ^
    "Write-Host '             PROCESSOR: ' -NoNewline; Write-Host $cpu -ForegroundColor Cyan; " ^
    "Write-Host '             MEMORY:    ' -NoNewline; Write-Host \"$ram GB Installed\" -ForegroundColor Cyan; " ^
    "Write-Host '             GRAPHICS:  ' -NoNewline; Write-Host ($gpu -join ' | ') -ForegroundColor Cyan; " ^
    "Write-Host '             BASEBOARD: ' -NoNewline; Write-Host $mobo -ForegroundColor Cyan; " ^
    "Write-Host '             BIOS VER:  ' -NoNewline; Write-Host $bios -ForegroundColor Cyan;"

echo.
echo %M0%%BAR:~0,80%
echo.
call :LOG "SUCCESS" "SYSTEM" "Hardware specifications successfully displayed."
echo            [Press any key to return to Main Menu...]
pause >nul
goto :MENU

:: ---------------------------------------------------------------------------
:: HELP & INFORMATION PAGES
:: ---------------------------------------------------------------------------
:FUNC_HELP
cls
call :PRINT_HEADER
echo.
echo           -- HELP ^& INFORMATION (PAGE 1 OF 3) --------------------------------------------
echo.
echo            [ ABOUT ]
echo             Primus is a system maintenance utility designed to safely perform
echo             common Windows cleanup tasks, repair and optimisations.
echo.
echo            [ LOGGING SYSTEM ]
echo             Location:  %ProgramData%\Primus\Logs\
echo             Retention: 30 Days (Automatic background cleanup)
echo             Format:    Primus_YYYYMMDD_HHMMSS.log (Locale-independent ISO)
echo.
echo            [ SAFETY PROTOCOLS ]
echo             * Always create a Restore Point before major operations.
echo             * Active/In-use files are automatically skipped during cleanup.
echo             * WMI crash-guards and transactional rollbacks protect OS state.
echo             * All destructive operations require Y/N confirmation.
echo.
echo            [ SUPPORT ]
echo             GitHub: https://github.com/R4in84/Primus
echo.
echo           ================================================================================
echo            [Press any key to view Tool Descriptions...]
pause >nul

cls
call :PRINT_HEADER
echo.
echo           -- TOOL DESCRIPTIONS (PAGE 2 OF 3) ---------------------------------------------
echo.
echo            [ SYSTEM RECOVERY ]
echo             Creates VSS snapshots, purges old backups, and performs bare-metal
echo             exports of core registry hives and 3rd-party hardware drivers.
echo.
echo            [ SYSTEM MAINTENANCE ]
echo             Clears temporary directories, rebuilds broken icon caches, deep
echo             cleans browser telemetry, and optimises the WinSxS store.
echo.
echo            [ SYSTEM DIAGNOSTICS ^& REPAIR ]
echo             Queries file system dirty bits, schedules offline volume repairs,
echo             and utilises native SFC/DISM tools to fix core image corruption.
echo.
echo            [ NETWORK OPTIMISATION ]
echo             Flushes DNS/ARP routing tables, performs Winsock/TCP stack resets,
echo             manages active DNS routing, and toggles advanced network latency
echo             and security tweaks (QoS, RSC, Nagle's, NetBIOS, and LLMNR).
echo.
echo           ================================================================================
echo            [Press any key to view Next Page...]
pause >nul

cls
call :PRINT_HEADER
echo.
echo           -- TOOL DESCRIPTIONS (PAGE 3 OF 3) ---------------------------------------------
echo.
echo            [ SYSTEM OPTIMISATION ]
echo             Optimises drives via SSD trimming and HDD defragmentation, manages
echo             System Compression (CompactOS), and caps VSS/Reserved Storage.
echo.
echo            [ SECURITY SUITE ]
echo             Downloads Microsoft Safety Scanner (x86/x64/ARM64 auto-detect), 
echo             resets Firewall profiles, and utilises Safe Mode for Defender cleans.
echo.
echo            [ PRIVACY ^& TELEMETRY ]
echo             Disables OS Telemetry, Error Reporting (WER), CEIP Tasks, Activity
echo             History, Tailored Experiences, Cortana/Web Search, Ad IDs, and Location.
echo.
echo            [ SYSTEM UI ^& APPS ]
echo             Toggles Windows 11 UI settings (Classic Context Menu, Explorer clutter)
echo             and utilises Winget to globally upgrade apps and deploy core runtimes.
echo.
echo           ================================================================================
call :LOG "INFO" "SYSTEM" "User accessed Help & Information module."
echo            [Press any key to return to Main Menu...]
pause >nul
goto :MENU

:: ---------------------------------------------------------------------------
:: GLOBAL CLEANUP ENGINES
:: ---------------------------------------------------------------------------
:PURGE_DIR
setlocal DisableDelayedExpansion
if not exist "%~1" endlocal & exit /b
:: Delete top-level files only (avoids following directory junctions); preserve active session log if LOG_DIR fell back to %TEMP%
if /i "%~1"=="%LOG_DIR%" (
    for /f "delims=" %%f in ('dir /a:-d-l /b "%~1" 2^>nul') do (
        if /i not "%~1\%%f"=="%LOG_FILE%" del /q /f /a:-l "%~1\%%f" >nul 2>&1
    )
) else (
    del /q /f /a:-l "%~1\*" >nul 2>&1
)
:: Remove top-level subdirectories safely (rd /s /q removes junctions without deleting junction targets)
for /f "delims=" %%i in ('dir /a:d /b "%~1" 2^>nul') do (
    if /i not "%~1\%%i"=="%LOG_DIR%" rd /s /q "%~1\%%i" >nul 2>&1
)
endlocal
exit /b

:CLEAN_CHROMIUM
setlocal DisableDelayedExpansion
if exist "%~1" (
    for /d %%i in ("%~1\*") do (
        for %%C in ("Cache" "Code Cache" "GPUCache" "DawnGraphiteCache" "DawnWebGPUCache") do (
            if exist "%%i\%%~C\" rd /s /q "%%i\%%~C" >nul 2>&1
        )
    )
)
endlocal
exit /b

:CLEAN_GECKO
setlocal DisableDelayedExpansion
if exist "%~1" (
    for /d %%i in ("%~1\*") do (
        for %%C in ("cache2" "jumpListCache" "startupCache") do (
            if exist "%%i\%%~C\" rd /s /q "%%i\%%~C" >nul 2>&1
        )
    )
)
endlocal
exit /b

:CLEAN_OPERA
setlocal DisableDelayedExpansion
for %%R in ("%~1" "%~2") do (
    if not "%%~R"=="" if exist "%%~R" (
        for %%C in ("Cache" "Code Cache" "GPUCache" "Default\Cache" "Default\Code Cache" "Default\GPUCache") do (
            if exist "%%~R\%%~C\" rd /s /q "%%~R\%%~C" >nul 2>&1
        )
    )
)
endlocal
exit /b

:: ---------------------------------------------------------------------------
:: GLOBAL LOGIC ENGINES
:: ---------------------------------------------------------------------------
:GET_TIMESTAMP
set "NOW_TIME="
for /f "delims=" %%A in ('%PS% "(Get-Date).ToString('yyyyMMdd_HHmmss')" 2^>nul') do set "NOW_TIME=%%A"
if not defined NOW_TIME (
    set "NOW_TIME=!FILE_TIME!_!RANDOM!"
) else (
    set "SESSION_DATE=!NOW_TIME:~0,4!-!NOW_TIME:~4,2!-!NOW_TIME:~6,2!"
)
exit /b

:CHECK_UPDATES
:: Actively queries GitHub API with a 3-second timeout to prevent script freezing if offline.
%PS% ^
    "try { " ^
    "  $latest = (Invoke-RestMethod -Uri 'https://api.github.com/repos/r4in84/primus/releases/latest' -TimeoutSec 3 -ErrorAction Stop).tag_name; " ^
    "  if ($latest) { " ^
    "    $rStr = $latest.ToLower().Replace('v', ''); " ^
    "    $lStr = '%PRIMUS_VERSION%'.ToLower().Replace('v', ''); " ^
    "    if ([version]$rStr -gt [version]$lStr) { " ^
    "      Write-Host ''; " ^
    "      Write-Host '   [ ALERT ] ' -NoNewline -ForegroundColor DarkYellow; " ^
    "      Write-Host 'A new version of Primus is available ' -NoNewline; " ^
    "      Write-Host \"($latest) \" -NoNewline -ForegroundColor Green; " ^
    "      Write-Host 'https://github.com/R4in84/Primus/releases/latest' -ForegroundColor Cyan; " ^
    "      Write-Host ''; " ^
    "      Start-Sleep -Seconds 3; " ^
    "    } " ^
    "  } " ^
    "} catch { }"
exit /b

:PAUSE_RET
echo.
if "%~1"=="" (echo %M2%[Press any key to return...]) else (echo %M2%[Press any key to return to %~1...])
pause >nul
exit /b

:REQUIRE_WINGET
where winget >nul 2>&1
if errorlevel 1 (
    echo %M2%[ ERROR ] Microsoft Winget ^(App Installer^) is not installed on this system.
    call :LOG "ERROR" "SOFTWARE" "Winget not found on system."
    call :PAUSE_RET & exit /b 1
)
exit /b 0

:ASK_CONFIRM
:: Usage: call :ASK_CONFIRM "Prompt" ["SILENT"|"CancelCategory"] ["CancelLogMsg"] ["TimeoutSec"]
set "confirm_ans="
set /p "confirm_ans=%BS%%M2%[ CONFIRM ] %~1 (Y/N) :> "
if /i "!confirm_ans!"=="Y" exit /b 0
if /i "!confirm_ans!"=="N" (
    if /i not "%~2"=="SILENT" (
        echo. & echo %M2%[ INFO ] Operation cancelled. Returning...
        if not "%~2"=="" if not "%~3"=="" call :LOG "WARNING" "%~2" "%~3"
        set "c_wait=%~4"
        if not defined c_wait set "c_wait=1"
        timeout /t !c_wait! >nul
    )
    exit /b 1
)
echo %M2%[ ERROR ] Invalid input. Please enter Y or N.
goto :ASK_CONFIRM

:ASK_REBOOT
call :ASK_CONFIRM "Restart computer now?" "SILENT"
if !errorlevel! equ 0 (call :LOG "INFO" "CORE" "Initiating system reboot for %~1." & shutdown /r /t 5 /c "Primus: Rebooting to apply %~1..." & exit)
exit /b

:EVAL_STATUS
set "EVAL_MSG_ERR=%~3"
set "EVAL_MSG_SUC=%~4"
if "%~1"=="0" (
    echo %M2%[ STATUS ] !EVAL_MSG_SUC!
    call :LOG "SUCCESS" "%~2" "%~4"
) else (
    echo %M2%[ ERROR ] !EVAL_MSG_ERR!
    call :LOG "ERROR" "%~2" "%~3"
)
exit /b

:TOGGLE_PRIV_POLICY
:: Usage: call :TOGGLE_PRIV_POLICY "Title" "OptSubject" "FriendlyName" "PolKey" "PolVal" "PolData" "PolHex" ["AuxKey|AuxVal|AuxType|DisData|EnDataOrDEL"]
set "TP_TITLE=%~1" & set "TP_OPT=%~2" & set "TP_NAME=%~3" & set "TP_KEY=%~4" & set "TP_VAL=%~5" & set "TP_DATA=%~6" & set "TP_HEX=%~7" & set "TP_AUX=%~8"
call :PROMPT_TOGGLE "!TP_TITLE!" "Disable !TP_OPT! (Privacy Mode)" "Enable !TP_OPT!  (Windows Default)" "RETURN TO PRIVACY MENU"
if !errorlevel! equ 0 exit /b
set "TP_STATE=!errorlevel!"
cls & call :PRINT_HEADER & echo.
if defined TP_AUX (
    for /f "tokens=1-5 delims=|" %%A in ("!TP_AUX!") do (
        if "!TP_STATE!"=="1" (
            reg add "%%A" /v "%%B" /t %%C /d "%%D" /f >nul 2>&1
        ) else (
            if /i "%%E"=="DEL" (reg delete "%%A" /v "%%B" /f >nul 2>&1) else (reg add "%%A" /v "%%B" /t %%C /d "%%E" /f >nul 2>&1)
        )
    )
)
if "!TP_STATE!"=="1" (
    set "S_MSG=disabled"
    call :REG_ENGINE "!TP_NAME!" "ADD" "!TP_KEY!" "!TP_VAL!" "REG_DWORD" "!TP_DATA!" "!TP_HEX!"
) else (
    set "S_MSG=restored"
    call :REG_ENGINE "!TP_NAME!" "DEL" "!TP_KEY!" "!TP_VAL!"
)
exit /b

:REG_ENGINE
:: Usage: call :REG_ENGINE "Friendly Name" "Mode(ADD/DEL)" "Key" "Value" "Type" "Data" "VerifValue"
set "F_NAME=%~1" & set "R_MODE=%~2" & set "R_KEY=%~3" & set "R_VAL=%~4" & set "R_TYPE=%~5" & set "R_DATA=%~6" & set "R_VER=%~7"
if not defined REG_CAT set "REG_CAT=PRIVACY"
call :LOG "PROCESS" "!REG_CAT!" "Adjusting !F_NAME!..."
if /i "!R_MODE!"=="ADD" (
    echo %M2%[ PROCESS ] Injecting Registry Key...
    reg add "!R_KEY!" /v "!R_VAL!" /t !R_TYPE! /d !R_DATA! /f >nul 2>&1
    reg query "!R_KEY!" /v "!R_VAL!" 2>nul | find /i "!R_VER!" >nul
    set "CHK=!errorlevel!"
) else (
    echo %M2%[ PROCESS ] Removing Registry Key...
    reg delete "!R_KEY!" /v "!R_VAL!" /f >nul 2>&1
    reg query "!R_KEY!" /v "!R_VAL!" >nul 2>&1
    set "CHK=!errorlevel!"
)
set "FAIL=0"
if /i "!R_MODE!"=="ADD" if "!CHK!" neq "0" set "FAIL=1"
if /i "!R_MODE!"=="DEL" if "!CHK!" equ "0" set "FAIL=1"
if "!FAIL!"=="1" (
    echo %M2%[ WARNING ] Verification failed ^(Registry lock or GPO detected^).
    call :LOG "WARNING" "!REG_CAT!" "!F_NAME! verification failed."
) else (
    echo %M2%[ STATUS ] !F_NAME! successfully !S_MSG!.
    call :LOG "SUCCESS" "!REG_CAT!" "!F_NAME! updated via Registry."
)
set "REG_CAT="
if "!REG_NOPAUSE!"=="1" (set "REG_NOPAUSE=" & exit /b)
call :PAUSE_RET & exit /b

:SVC_ENGINE
:: Usage: call :SVC_ENGINE "ServiceName" "STOP|START|DISABLE|ENABLE|DELAYED"
if /i "%~2"=="STOP" (net stop "%~1" /y >nul 2>&1)
if /i "%~2"=="START" (net start "%~1" >nul 2>&1)
if /i "%~2"=="DISABLE" (sc config "%~1" start= disabled >nul 2>&1)
if /i "%~2"=="ENABLE" (sc config "%~1" start= auto >nul 2>&1)
if /i "%~2"=="DELAYED" (sc config "%~1" start= delayed-auto >nul 2>&1)
exit /b

:RESTART_EXPLORER
:: Usage: call :RESTART_EXPLORER ["NO_KILL"]
:: Lets winlogon.exe respawn Explorer natively (unelevated, correct interactive user) first;
:: only launches de-elevated via Task Scheduler (RunLevel Limited) if AutoRestartShell is disabled.
if /i not "%~1"=="NO_KILL" taskkill /f /im explorer.exe >nul 2>&1
timeout /t 2 /nobreak >nul
tasklist /fi "imagename eq explorer.exe" 2>nul | find /i "explorer.exe" >nul && exit /b 0
%PS% "try { $t='Primus_RestartExplorer'; $act=New-ScheduledTaskAction -Execute ($env:WINDIR + '\explorer.exe'); $set=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries; $u=if($env:INTERACTIVE_USER){$env:INTERACTIVE_USER}else{$env:USERNAME}; try { $pr=New-ScheduledTaskPrincipal -UserId $u -LogonType Interactive -RunLevel Limited; Register-ScheduledTask -TaskName $t -Action $act -Principal $pr -Settings $set -Force -ErrorAction Stop | Out-Null } catch { $pr=New-ScheduledTaskPrincipal -UserId ($env:USERDOMAIN + '\' + $env:USERNAME) -LogonType Interactive -RunLevel Limited; Register-ScheduledTask -TaskName $t -Action $act -Principal $pr -Settings $set -Force -ErrorAction Stop | Out-Null }; Start-ScheduledTask -TaskName $t -ErrorAction Stop; Start-Sleep -Milliseconds 500; Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction SilentlyContinue; exit 0 } catch { exit 1 }" >nul 2>&1
if !errorlevel! neq 0 start "" "%WINDIR%\explorer.exe"
exit /b 0

:CHECK_FREE_SPACE
:: Evaluates live free space on %SystemDrive% (requires >= 2GB). Falls back gracefully if query fails.
set "LOW_SPACE=0"
for /f "tokens=1,2 delims=#" %%A in ('%PS% "try { $f = [long]([System.IO.DriveInfo]($env:SystemDrive + '\')).AvailableFreeSpace; $gb = [math]::Round($f/1GB,1); $low = if ($f -lt 2GB) { 1 } else { 0 }; '{0}#{1} GB' -f $low, $gb } catch { '0#N/A' }" 2^>nul') do (
    set "LOW_SPACE=%%A"
    if not "%%B"=="N/A" set "SYS_FREE=%%B"
)
if "!LOW_SPACE!"=="1" (
    echo.
    echo %M2%[ WARNING ] CRITICAL: Low disk space detected on %SystemDrive%\ ^(!SYS_FREE!^).
    echo %M2%[ WARNING ] This operation requires at least 2GB of free space to run safely.
    echo.
    call :ASK_CONFIRM "Force execution anyway (Not Recommended)?" "SILENT"
    if !errorlevel! neq 0 exit /b 1
)
exit /b 0

:TRACK_SPACE_START
if "!AUTO_CLEAN!"=="1" exit /b
set "TRACK_TARGET=%~1"
set "SPACE_BEFORE=0"
if "%~1"=="" (
    set "TRACK_MODE=GLOBAL"
    for /f "delims=" %%A in ('%PS% "[long]([System.IO.DriveInfo]($env:SystemDrive + '\')).AvailableFreeSpace" 2^>nul') do set "SPACE_BEFORE=%%A"
) else (
    set "TRACK_MODE=FOLDER"
    for /f "delims=" %%A in ('%PS% "$paths = $env:TRACK_TARGET.Split([char]124); [long]$total = 0; foreach($p in $paths){ if(Test-Path -LiteralPath $p){ $sum = (Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum; if($sum) { $total += [long]$sum } } }; $total" 2^>nul') do set "SPACE_BEFORE=%%A"
)
if defined SPACE_BEFORE set "SPACE_BEFORE=!SPACE_BEFORE: =!"
if not defined SPACE_BEFORE set "SPACE_BEFORE=0"
exit /b

:TRACK_SPACE_END
if "!AUTO_CLEAN!"=="1" exit /b
if not defined SPACE_BEFORE set "SPACE_BEFORE=0"
if not defined SESSION_TOTAL_BYTES set "SESSION_TOTAL_BYTES=0"
set "SPACE_SAVED=0.00 KB"
set "PS_FMT=$saved=[math]::Max([long]0,$rawSaved); $newTotal=$st+$saved; $fmt=if($rawSaved -le 0){'0.00 KB'}elseif($rawSaved -ge 1GB){'{0:N2} GB' -f ($rawSaved/1GB)}elseif($rawSaved -ge 1MB){'{0:N2} MB' -f ($rawSaved/1MB)}else{'{0:N2} KB' -f ($rawSaved/1KB)}; $freeGb=[math]::Round(([System.IO.DriveInfo]($env:SystemDrive + '\')).AvailableFreeSpace/1GB,1); '{0}#{1}#{2} GB' -f $newTotal, $fmt, $freeGb"
if "!TRACK_MODE!"=="GLOBAL" (
    for /f "tokens=1-3 delims=#" %%A in ('%PS% "Start-Sleep -Seconds 2; [long]$sb=$env:SPACE_BEFORE; [long]$st=$env:SESSION_TOTAL_BYTES; $rawSaved=[long]([System.IO.DriveInfo]($env:SystemDrive + '\')).AvailableFreeSpace - $sb; !PS_FMT!" 2^>nul') do (set "SESSION_TOTAL_BYTES=%%A" & set "SPACE_SAVED=%%B" & set "SYS_FREE=%%C")
) else (
    for /f "tokens=1-3 delims=#" %%A in ('%PS% "$paths=$env:TRACK_TARGET.Split([char]124); [long]$after=0; foreach($p in $paths){if(Test-Path -LiteralPath $p){$s=(Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum; if($s){$after+=[long]$s}}}; [long]$sb=$env:SPACE_BEFORE; [long]$st=$env:SESSION_TOTAL_BYTES; $rawSaved=$sb - $after; !PS_FMT!" 2^>nul') do (set "SESSION_TOTAL_BYTES=%%A" & set "SPACE_SAVED=%%B" & set "SYS_FREE=%%C")
)
echo %M2%[ STATUS ] Reclaimed Disk Space: !SPACE_SAVED!
call :LOG "INFO" "MAINTENANCE" "Operation reclaimed !SPACE_SAVED! of disk space."
exit /b

:PROMPT_TOGGLE
:: Usage: call :PROMPT_TOGGLE "TITLE" "Option 1 Text" "Option 2 Text" "Return Footer Text" ["Info Line 1"] ["Info Line 2"]
call :PRINT_SUB_HEADER "%~1"
if not "%~5"=="" echo %M1%[ NOTE ] %~5
if not "%~6"=="" echo %M1%         %~6
if not "%~5"=="" echo.
echo %M1%[1] %~2
echo %M1%[2] %~3
call :MENU_FOOTER "R" "%~4"
set "TOGGLE_CHOICE="
set /p "TOGGLE_CHOICE=%BS%%M0%[Selection] :> "
if "!TOGGLE_CHOICE!"=="1" exit /b 1
if "!TOGGLE_CHOICE!"=="2" exit /b 2
if /i "!TOGGLE_CHOICE!"=="R" exit /b 0
goto :PROMPT_TOGGLE

:RUN
:: Usage: call :RUN "Category" "Process Msg" "Success Msg" "Error Msg" "Command"
cls & call :PRINT_HEADER & echo.
call :LOG "PROCESS" "%~1" "%~2..."
echo %M2%[ PROCESS ] %~2...
%~5 >nul 2>&1
call :EVAL_STATUS !errorlevel! "%~1" "%~4" "%~3"
call :PAUSE_RET & exit /b

:DISM_EVAL
:: Usage: call :DISM_EVAL "-CheckHealth|-ScanHealth" "Label"
%PS% "$state = [string](Repair-WindowsImage -Online %~1 -ErrorAction SilentlyContinue).ImageHealthState; if ($state -eq 'Healthy') { Write-Host '    [ STATUS ] SUCCESS: No component store corruption detected.' -ForegroundColor Green; exit 0 } elseif ($state -eq 'Repairable') { Write-Host '    [ WARNING ] REPAIRABLE: Corruption detected. Please run Deep Image Repair (Option 4).' -ForegroundColor DarkYellow; exit 1 } elseif ($state -eq 'NonRepairable') { Write-Host '    [ CRITICAL ] UNREPAIRABLE: Image is corrupted and cannot be repaired.' -ForegroundColor Red; exit 2 } else { Write-Host '    [ ERROR ] DISM failed to execute or return status.' -ForegroundColor Gray; exit 3 }"
set "DISM_ST=!errorlevel!"
if !DISM_ST! equ 0 call :LOG "SUCCESS" "REPAIR" "DISM %~2: Component store healthy."
if !DISM_ST! equ 1 call :LOG "WARNING" "REPAIR" "DISM %~2: Repairable corruption detected."
if !DISM_ST! equ 2 call :LOG "ERROR" "REPAIR" "DISM %~2: Non-repairable image corruption detected."
if !DISM_ST! geq 3 call :LOG "ERROR" "REPAIR" "DISM %~2 failed to execute or return status."
exit /b !DISM_ST!

:: ---------------------------------------------------------------------------
:: LOGGING ENGINE
:: ---------------------------------------------------------------------------
:LOG
:: Usage: call :LOG "LEVEL" "CATEGORY" "Message"
set "log_lvl=%~1"
set "log_cat=%~2"
set "log_msg=%~3"
set "log_lvl=!log_lvl!       "
set "log_lvl=!log_lvl:~0,7!"
set "log_cat=!log_cat!            "
set "log_cat=!log_cat:~0,12!"
set "log_time=!TIME:~0,8!"
set "log_time=!log_time: =0!"
set "log_time=!log_time:.=:!"
set "cur_log_hr=!log_time:~0,2!"
if "!LAST_LOG_HOUR!"=="23" if "!cur_log_hr!"=="00" (
    for /f "delims=" %%D in ('%PS% "(Get-Date).ToString('yyyy-MM-dd')" 2^>nul') do set "SESSION_DATE=%%D"
)
set "LAST_LOG_HOUR=!cur_log_hr!"
echo [!SESSION_DATE! !log_time!] [!log_cat!] [!log_lvl!] : !log_msg! >> "!LOG_FILE!"
exit /b

:FUNC_EXIT
:: Calculate formatted totals and exact end time simultaneously via PowerShell
if not defined SESSION_TOTAL_BYTES set "SESSION_TOTAL_BYTES=0"
set "SESSION_TOTAL_FORMATTED="
set "SESSION_END_TIME="
for /f "tokens=1,2 delims=#" %%A in ('%PS% "[long]$t = $env:SESSION_TOTAL_BYTES; $fmt = if ($t -le 0) { '0.00 KB' } elseif ($t -ge 1GB) { '{0:N2} GB' -f ($t/1GB) } elseif ($t -ge 1MB) { '{0:N2} MB' -f ($t/1MB) } else { '{0:N2} KB' -f ($t/1KB) }; $end = (Get-Date).ToString('HH:mm'); '{0}#{1}' -f $fmt, $end" 2^>nul') do (
    set "SESSION_TOTAL_FORMATTED=%%A"
    set "SESSION_END_TIME=%%B"
)

:: Graceful Native Fallbacks in case PowerShell fails or is blocked
if not defined SESSION_TOTAL_FORMATTED set "SESSION_TOTAL_FORMATTED=!SESSION_TOTAL_BYTES! Bytes"
if not defined SESSION_END_TIME (
    set "SESSION_END_TIME=!TIME:~0,5!"
    set "SESSION_END_TIME=!SESSION_END_TIME: =0!"
)

call :LOG "SYSTEM" "CORE" "Primus v!PRIMUS_VERSION! Session Terminated Safely."
call :LOG "INFO" "CORE" "Session Duration: !CURRENT_TIME! to !SESSION_END_TIME!. Total Space Reclaimed: !SESSION_TOTAL_FORMATTED!"

:: Append the visual summary footer directly to the log file
(
echo.
echo ================================================================================
echo                            P R I M U S   S U M M A R Y
echo ================================================================================
echo  Session Start:   !CURRENT_TIME!
echo  Session End:     !SESSION_END_TIME!
echo  Space Reclaimed: !SESSION_TOTAL_FORMATTED!
echo ================================================================================
echo.
) >> "!LOG_FILE!"

cls
echo.
echo.
echo.
echo           ================================================================================
echo                                   Primus Session Terminated Safely
echo           ================================================================================
echo.
echo              Session Start:   !CURRENT_TIME!
echo              Session End:     !SESSION_END_TIME!
echo              Space Reclaimed: !SESSION_TOTAL_FORMATTED!
echo              Log File:        !LOG_FILE!
echo.
echo           ================================================================================
echo                                        Quitting Application...                            
echo           ================================================================================
timeout /t 5 >nul
endlocal
exit