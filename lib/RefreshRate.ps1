function Get-PowerStatus {
    [System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus.ToString()
}

function Get-SettledPowerStatus {
    # Windows can still report the previous power source just after a power event.
    Start-Sleep -Seconds 2
    for ($attempt = 0; $attempt -lt 3; $attempt++) {
        $status = Get-PowerStatus
        if ($status -in 'Online', 'Offline') { return $status }
        if ($attempt -lt 2) { Start-Sleep -Milliseconds 500 }
    }
    return 'Unknown'
}

function Get-DisplayRates($Display) {
    if (!$Display.GdiDeviceName) { throw 'Missing display device name.' }
    if (-not ('AutoRefresh.DisplayModes' -as [type])) {
        Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;

namespace AutoRefresh {
    public static class DisplayModes {
        // Only the fields needed from the Windows SDK DEVMODEW structure.
        [StructLayout(LayoutKind.Explicit, Size = 220)]
        private struct DeviceMode {
            [FieldOffset(68)] public ushort Size;
            [FieldOffset(168)] public uint BitsPerPixel;
            [FieldOffset(172)] public uint Width;
            [FieldOffset(176)] public uint Height;
            [FieldOffset(184)] public uint Frequency;
        }

        [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern bool EnumDisplaySettingsExW(
            string device, int index, ref DeviceMode mode, uint flags);

        public static uint[] GetRates(string device) {
            var mode = new DeviceMode { Size = (ushort)Marshal.SizeOf(typeof(DeviceMode)) };
            if (!EnumDisplaySettingsExW(device, -1, ref mode, 0))
                throw new System.InvalidOperationException("Cannot read current display mode.");

            var rates = new System.Collections.Generic.List<uint>();
            var current = mode;
            for (int i = 0; EnumDisplaySettingsExW(device, i, ref mode, 0); i++) {
                if (mode.Width == current.Width && mode.Height == current.Height &&
                    mode.BitsPerPixel == current.BitsPerPixel && mode.Frequency > 1)
                    rates.Add(mode.Frequency);
            }
            return rates.ToArray();
        }
    }
}
'@
    }
    [AutoRefresh.DisplayModes]::GetRates($Display.GdiDeviceName) | Sort-Object -Unique
}

function Select-RefreshRate([double[]]$Rates, [string]$Power) {
    $valid = @($Rates | Where-Object { $_ -gt 1 } | Sort-Object)
    if (!$valid.Count) { return }
    if ($Power -eq 'Online') { return $valid[-1] }
    if ($Power -eq 'Offline') {
        if ($valid -contains 60) { return 60 }
        return $valid[0]
    }
}

function Update-RefreshRates {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Power)

    foreach ($display in Get-DisplayInfo) {
        if (-not $display.Active) { continue }

        try {
            $rates = Get-DisplayRates $display
            $target = Select-RefreshRate -Rates $rates -Power $power
            if (!$target) {
                Write-Warning "No usable rates for display $($display.DisplayId)."
                continue
            }

            $description = "Display $($display.DisplayId) at $($display.Mode.Width)x$($display.Mode.Height)"
            Write-Verbose "$description ($power): $rates Hz available, $target Hz selected."
            if ($display.Mode.RefreshRate -eq $target) { continue }
            if ($PSCmdlet.ShouldProcess($description, "Set refresh rate to $target Hz")) {
                Set-DisplayRefreshRate -DisplayId $display.DisplayId -RefreshRate $target
            }
        } catch {
            Write-Warning "Display $($display.DisplayId): $($_.Exception.Message)"
        }
    }
}
