# Exercise the published module without querying or applying a live configuration.
$ErrorActionPreference = 'Stop'
Import-Module DisplayConfig
. "$PSScriptRoot/../lib/RefreshRate.ps1"

# One active path pointing to target mode zero.
$config = [MartinGC94.DisplayConfig.API.DisplayConfig]::new()
$config.AvailablePathIndexes = @(0)
$config.PathArray = @(@{ flags = 1; targetInfo = @{ TargetModeInfoIdx = 0 } })
$config.ModeArray = @(@{ infoType = 2 })

foreach ($case in @(
    @{ Power = 'Offline'; Expected = 60 }
    @{ Power = 'Online'; Expected = 240 }
)) {
    $target = Select-RefreshRate -Rates @(60, 144, 240) -Power $case.Power
    # -DisplayConfig edits the supplied object in memory. Never apply it.
    $config = Set-DisplayRefreshRate -DisplayConfig $config -DisplayId 1 -RefreshRate $target
    if ($config.GetDisplayRefreshRate(1) -ne $case.Expected) {
        throw "Unexpected rate for $($case.Power)"
    }
}
'DisplayConfig in-memory updates passed.'

# Compile and call the native reader under Windows PowerShell using an invalid device.
if ($env:OS -eq 'Windows_NT') {
    try {
        Get-DisplayRates @{ GdiDeviceName = 'AutoRefreshInvalidDevice' }
        throw 'An invalid device returned display modes.'
    } catch {
        if ($_.Exception.GetBaseException().Message -ne 'Cannot read current display mode.') { throw }
    }
    'Windows display reader rejected the invalid device.'
}
