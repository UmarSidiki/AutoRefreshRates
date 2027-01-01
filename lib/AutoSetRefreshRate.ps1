[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'
try {
    Add-Type -AssemblyName System.Windows.Forms
    Import-Module DisplayConfig
    . "$PSScriptRoot/RefreshRate.ps1"

    $power = Get-SettledPowerStatus
    if ($power -eq 'Unknown') {
        Write-Warning 'Power status is unknown. Skipping display changes.'
        return
    }

    Update-RefreshRates -Power $power
} catch {
    Write-Warning "Skipping refresh rate update: $($_.Exception.Message)"
}
