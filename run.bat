@echo off
setlocal enabledelayedexpansion

:: ANSI escape codes for colors
for /F %%a in ('echo prompt $E ^| cmd') do set "ESC=%%a"
set "RESET=%ESC%[0m"
set "RED=%ESC%[91m"
set "GREEN=%ESC%[92m"
set "YELLOW=%ESC%[93m"
set "CYAN=%ESC%[96m"
set "BOLD=%ESC%[1m"

:: ============================================================================
:: Auto Refresh Rate - Installer
::
:: This script ensures the environment is set up correctly, installs
:: dependencies, and creates the scheduled task.
::
:: What it does:
:: 1. Checks for Administrator privileges.
:: 2. Executes 'lib\install.ps1' to install necessary PowerShell modules.
:: 3. Creates and registers a scheduled task from a template.
::
:: Developer: https://github.com/UmarSidiki
:: ============================================================================

echo %BOLD%%CYAN%===============================================%RESET%
echo %BOLD%%CYAN%      Auto Refresh Rate Manager - Installer      %RESET%
echo %BOLD%%CYAN%   Developed by: https://github.com/UmarSidiki   %RESET%
echo %BOLD%%CYAN%===============================================%RESET%
echo.

:: ----------------------------------------------------------------------------
:: 1. Check for Administrator Privileges
:: ----------------------------------------------------------------------------
echo %YELLOW%Checking for administrator privileges...%RESET%
>nul 2>&1 "%SYSTEMROOT%\system32\cacls.exe" "%SYSTEMROOT%\system32\config\system"
if '%errorlevel%' NEQ '0' (
    echo %RED%%BOLD%ERROR: This script requires administrator privileges.%RESET%
    echo %RED%Please right-click on 'run.bat' and select "Run as administrator".%RESET%
    echo.
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    exit /b 1
)
echo %GREEN%SUCCESS: Running with administrator privileges.%RESET%
echo.

:: Set script directory
pushd "%~dp0"

:: ----------------------------------------------------------------------------
:: 2. Install Dependencies via PowerShell
:: ----------------------------------------------------------------------------
set "INSTALL_SCRIPT=lib\install.ps1"

if not exist "%INSTALL_SCRIPT%" (
    echo %RED%%BOLD%ERROR: Installation script not found at '%INSTALL_SCRIPT%'.%RESET%
    echo %RED%Please ensure the 'lib' folder and its contents are present.%RESET%
    echo.
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    popd
    exit /b 1
)

echo %CYAN%Step 1/2: Installing dependencies via PowerShell...%RESET%
powershell -NoProfile -ExecutionPolicy Bypass -File "%INSTALL_SCRIPT%"

if %errorlevel% neq 0 (
    echo.
    echo %RED%%BOLD%ERROR: The PowerShell script for dependencies failed.%RESET%
    echo %RED%Please check the output above for specific errors.%RESET%
    echo.
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    popd
    exit /b 1
)
echo %GREEN%Dependencies installed successfully.%RESET%
echo.

:: ----------------------------------------------------------------------------
:: 3. Create Scheduled Task from Template
:: ----------------------------------------------------------------------------
echo %CYAN%Step 2/2: Creating scheduled task...%RESET%

set "TEMPLATE_DIR=template"
set "LIB_DIR=lib"
set "TEMPLATE_ENC=%TEMPLATE_DIR%\template.enc"
set "TEMPLATE_XML=%TEMP%\temp_decoded.xml"
set "OUTPUT_XML=%TEMP%\Auto Refresh Rate.xml"
set "TASK_NAME=Auto Refresh Rate"

:: Check for template file
if not exist "%TEMPLATE_ENC%" (
    echo %RED%%BOLD%Error: Encrypted template file not found at "%TEMPLATE_ENC%"%RESET%
    echo.
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    popd
    exit /b 1
)

:: Decrypt template
echo   - Decrypting task template...
powershell -Command "[System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String((Get-Content '%TEMPLATE_ENC%' -Raw))) | Out-File '%TEMPLATE_XML%' -Encoding UTF8"
if not exist "%TEMPLATE_XML%" (
    echo %RED%%BOLD%Error: Failed to decrypt template file.%RESET%
    echo.
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    popd
    exit /b 1
)

:: Find VBS script
set "VBS_FOUND="
for %%F in ("%LIB_DIR%\*.vbs") do (
    set "VBS_PATH=%~dp0%%F"
    set "VBS_FOUND=1"
    goto :foundvbs
)

:foundvbs
if not defined VBS_FOUND (
    echo %RED%%BOLD%Error: No VBS script found in "%LIB_DIR%".%RESET%
    del "%TEMPLATE_XML%"
    echo.
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    popd
    exit /b 1
)
echo   - Found VBS wrapper: "!VBS_PATH!"

:: Replace placeholder in XML
echo   - Preparing task XML with current user SID...
for /f "usebackq delims=" %%S in (`powershell -NoProfile -Command "(New-Object System.Security.Principal.NTAccount($env:USERDOMAIN, $env:USERNAME)).Translate([System.Security.Principal.SecurityIdentifier]).Value"`) do (
    set "CURRENT_SID=%%S"
)

if not defined CURRENT_SID (
    echo %RED%%BOLD%Error: Could not resolve current user's SID.%RESET%
    del "%TEMPLATE_XML%"
    echo.
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    popd
    exit /b 1
)
echo   - Using SID: !CURRENT_SID!

powershell -Command "(Get-Content '%TEMPLATE_XML%' -Raw) -replace '##VBS_PATH##', '!VBS_PATH!' -replace '<UserId>.*?</UserId>', ('<UserId>' + '!CURRENT_SID!' + '</UserId>') | Out-File '%OUTPUT_XML%' -Encoding Unicode"
if not exist "%OUTPUT_XML%" (
    echo %RED%%BOLD%Error: Failed to create final task XML file.%RESET%
    del "%TEMPLATE_XML%"
    echo.
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    popd
    exit /b 1
)

:: Create the scheduled task
echo   - Registering scheduled task...
schtasks /create /tn "%TASK_NAME%" /xml "%OUTPUT_XML%" /f > nul
set "TASK_RESULT=%errorlevel%"

:: Preserve the registration result across cleanup.
del "%TEMPLATE_XML%"
del "%OUTPUT_XML%"
popd

if not "%TASK_RESULT%"=="0" (
    echo %RED%%BOLD%ERROR: Failed to create the scheduled task '%TASK_NAME%'.%RESET%
    echo %RED%Try running this script as an administrator.%RESET%
    echo %YELLOW%Press any key to exit...%RESET%
    pause > nul
    exit /b %TASK_RESULT%
)

echo %GREEN%SUCCESS: Scheduled task '%TASK_NAME%' created successfully.%RESET%
echo.
echo %GREEN%%BOLD%Installation complete!%RESET%
echo.
echo %YELLOW%Press any key to close this window...%RESET%
pause > nul
exit /b 0
