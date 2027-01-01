$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$encoded = Get-Content "$root/template/template.enc" -Raw
[xml]$task = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encoded))
[xml]$query = $task.Task.Triggers.EventTrigger.Subscription
$filter = $query.QueryList.Query.Select.InnerText
if ($filter -ne "*[System[Provider[@Name='Microsoft-Windows-Kernel-Power'] and EventID=105]]") {
    throw "Unexpected power trigger: $filter"
}
$settings = $task.Task.Settings
if ($settings.MultipleInstancesPolicy -ne 'Queue' -or
    $settings.DisallowStartIfOnBatteries -ne 'false' -or
    $settings.StopIfGoingOnBatteries -ne 'false') {
    throw 'Power updates must queue and be allowed to finish on battery.'
}
'Scheduled task settings passed.'

# Probe the wrapper in isolation with a delayed child that returns a known exit code.
if ($env:OS -eq 'Windows_NT') {
    $dir = New-Item -ItemType Directory -Path (Join-Path $env:TEMP "Refresh rate test $([guid]::NewGuid())")
    try {
        Copy-Item "$root/lib/RunSilent.vbs" $dir.FullName
        Set-Content "$dir/AutoSetRefreshRate.ps1" 'Start-Sleep -Seconds 1; exit 23'
        & cscript.exe //nologo "$dir/RunSilent.vbs"
        if ($LASTEXITCODE -ne 23) { throw "Wrapper returned $LASTEXITCODE instead of 23." }
        # GitHub Actions propagates the last native exit code after the script.
        $global:LASTEXITCODE = 0
        'Wrapper waited for PowerShell and returned its exit code.'
    } finally {
        Remove-Item $dir.FullName -Recurse -Force
    }
}
