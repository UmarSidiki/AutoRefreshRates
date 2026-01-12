<#
============================================================================
 Auto Refresh Rate - Production Installer

 - Silently installs prerequisites (NuGet provider, trusts PSGallery, DisplayConfig module)
 - Generates a robust Task Scheduler XML (no baked SIDs or templates)
 - Registers the task to run a silent wrapper that executes AutoSetRefreshRate.ps1
 - Designed for Windows 10/11 and PowerShell 5.1+
============================================================================
#>

$ErrorActionPreference = 'Stop'

function Write-Info([string]$msg) { Write-Host $msg -ForegroundColor Cyan }
function Write-Ok  ([string]$msg) { Write-Host $msg -ForegroundColor Green }
function Write-Fail([string]$msg) { Write-Host $msg -ForegroundColor Red }

# Paths
$repoRoot = Split-Path -Path $MyInvocation.MyCommand.Path -Parent | Split-Path
$libDir   = Join-Path $repoRoot 'lib'
$vbsPath  = Join-Path $libDir 'RunSilent.vbs'
$taskName = 'Auto Refresh Rate'
$wscript  = Join-Path $env:WINDIR 'System32\wscript.exe'
$tempXml  = Join-Path $env:TEMP 'AutoRefreshRate.task.xml'

try {
        Write-Info 'Installing dependencies...'

        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

        if (-not (Get-PackageProvider -Name NuGet -ListAvailable -ErrorAction SilentlyContinue)) {
                Write-Info '  - Installing NuGet provider'
                Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force -Confirm:$false
        }

        $psg = Get-PSRepository -Name PSGallery -ErrorAction SilentlyContinue
        if ($psg -and $psg.InstallationPolicy -ne 'Trusted') {
                Write-Info '  - Trusting PSGallery'
                Set-PSRepository -Name PSGallery -InstallationPolicy Trusted
        }

        if (-not (Get-Module -Name DisplayConfig -ListAvailable)) {
                Write-Info '  - Installing DisplayConfig module'
                Install-Module -Name DisplayConfig -Scope CurrentUser -Force -AllowClobber -Confirm:$false
        }
        Write-Ok 'Dependencies ready.'

} catch {
        Write-Fail 'Dependency installation failed.'
        Write-Fail ($_.Exception.Message)
        exit 1
}