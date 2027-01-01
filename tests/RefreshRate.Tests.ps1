$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../lib/RefreshRate.ps1"

function Assert-Equal($actual, $expected) {
    if ($actual -ne $expected) { throw "Expected '$expected', got '$actual'." }
}

# Simulate the stale battery reading from issue #1.
$script:elapsed = 0
function Start-Sleep($Seconds, $Milliseconds) {
    $script:elapsed += 1000 * $Seconds + $Milliseconds
}
function Get-PowerStatus {
    if ($script:elapsed -lt 2000) { return 'Offline' }
    return 'Online'
}
$power = Get-SettledPowerStatus
Assert-Equal (Select-RefreshRate @(144, 240, 60) $power) 240
Assert-Equal (Select-RefreshRate @(48, 60, 240) Offline) 60
Assert-Equal (Select-RefreshRate @(165, 75) Offline) 75
Assert-Equal (Select-RefreshRate @(59.94) Online) 59.94
Assert-Equal (Select-RefreshRate @() Online) $null
Assert-Equal (Select-RefreshRate @(0, 1) Offline) $null
Assert-Equal (Select-RefreshRate @(60, 144) Unknown) $null

function Get-PowerStatus { return 'Unknown' }
$script:elapsed = 0
Assert-Equal (Get-SettledPowerStatus) 'Unknown'
Assert-Equal $script:elapsed 3000

function Get-DisplayInfo {
    [pscustomobject]@{ DisplayId = 1; Active = $false }
    [pscustomobject]@{ DisplayId = 2; Active = $true; Mode = @{ RefreshRate = 60 } }
    [pscustomobject]@{ DisplayId = 3; Active = $true; Mode = @{ RefreshRate = 144 } }
    [pscustomobject]@{ DisplayId = 4; Active = $true; Mode = @{ RefreshRate = 60 } }
}
function Get-DisplayRates($Display) {
    if ($Display.DisplayId -eq 2) { throw 'Simulated detection failure' }
    if ($Display.DisplayId -eq 3) { return 60, 144 }
    return 60, 240
}
$script:changes = @()
function Set-DisplayRefreshRate($DisplayId, $RefreshRate) {
    $script:changes += "$DisplayId=$RefreshRate"
}
Update-RefreshRates -Power Online -WarningVariable warnings -WarningAction SilentlyContinue
Assert-Equal $warnings.Count 1
Assert-Equal ($script:changes -join ',') '4=240'
Update-RefreshRates -Power Offline -WarningAction SilentlyContinue
Assert-Equal ($script:changes -join ',') '4=240,3=60'
Update-RefreshRates -Power Online -WhatIf -WarningAction SilentlyContinue
Assert-Equal ($script:changes -join ',') '4=240,3=60'
'Refresh rate simulations passed.'

# A rejected write on one display should let the next display update.
function Get-DisplayRates { return 60, 240 }
function Set-DisplayRefreshRate($DisplayId, $RefreshRate) {
    if ($DisplayId -eq 2) { throw 'Simulated driver rejection' }
    $script:changes += "$DisplayId=$RefreshRate"
}
$script:changes = @()
Update-RefreshRates -Power Online -WarningVariable rejected -WarningAction SilentlyContinue
Assert-Equal $rejected.Count 1
Assert-Equal ($script:changes -join ',') '3=240,4=240'

# Run the scheduled entry point with startup failures and no real display writes.
function Add-Type { throw 'Simulated assembly failure' }
$entry = "$PSScriptRoot/../lib/AutoSetRefreshRate.ps1"
& $entry -WhatIf -WarningVariable startup -WarningAction SilentlyContinue
Assert-Equal $startup.Count 1
if ($startup[0].Message -notmatch 'Simulated assembly failure') { throw 'Unexpected startup warning' }

function Add-Type {}
function Import-Module { throw 'Simulated missing DisplayConfig' }
& $entry -WhatIf -WarningVariable dependency -WarningAction SilentlyContinue
Assert-Equal $dependency.Count 1
if ($dependency[0].Message -notmatch 'Simulated missing DisplayConfig') { throw 'Unexpected dependency warning' }
'Startup and driver failure tests passed.'
