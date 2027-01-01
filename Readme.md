# Auto Refresh Rate Manager

[![Refresh rate tests](https://github.com/UmarSidiki/AutoRefreshRates/actions/workflows/test.yml/badge.svg)](https://github.com/UmarSidiki/AutoRefreshRates/actions/workflows/test.yml)

**Automatically adjusts your display refresh rate based on power state**

## Windows testers wanted

I’ve switched to Linux, so I can’t test charger changes on Windows myself. If you’re on Windows 10 or 11, please try the [plug/unplug test](#windows-hardware-check), especially if you have a 165 Hz or 240 Hz display.

If the rate gets stuck or you hit another bug, please [open an issue](https://github.com/UmarSidiki/AutoRefreshRates/issues/new). Include your Windows version, laptop or monitor model, resolution, and the rates you expected and observed on battery and AC. The preview output from `-WhatIf -Verbose` helps me reproduce the problem.

## Overview

This application automatically manages your display refresh rate to optimize battery life and performance:
- **On Battery**: Switches to 60 Hz if available, otherwise the lowest reported rate to conserve battery
- **On AC Power**: Switches to the highest available refresh rate for optimal performance

The application intelligently detects your display's supported refresh rates and chooses the best settings automatically. It runs as a Windows scheduled task that triggers on power state change events (AC/Battery transitions).

## Features

- ✅ Intelligent refresh rate detection and selection
- ✅ Selects rates per active display at its current resolution
- ✅ Automatic refresh rate switching based on power state
- ✅ Runs completely silently in the background (no console windows)
- ✅ No user interaction required after setup
- ✅ Event-driven execution (only runs when power state changes)
- ✅ Preview refresh rate changes with `-WhatIf`
- ✅ Easy installation and uninstallation
- ✅ Minimal system resources (only runs on power events)

## System Requirements

- Windows 10 or later
- PowerShell 5.1 or later
- Administrator privileges (required for scheduled task creation)
- Internet connection (for initial DisplayConfig module installation)
- Display adapter with multiple refresh rate support

## Installation

1. **Run the installer**:
   ```
   Right-click run.bat and select "Run as administrator"
   ```

2. **Grant administrator permissions** when prompted (required for scheduled task creation)

3. The installer will:
   - Install NuGet package provider (if needed)
   - Trust PSGallery repository
   - Install DisplayConfig PowerShell module
   - Create and register the scheduled task

If you’re upgrading, run `run.bat` as administrator again to replace the scheduled task. Keep the installation folder in place because the task runs the scripts from there.

## Uninstallation

1. **Run the uninstaller**:
   ```
   Double-click uninstall.bat
   ```

2. **Grant administrator permissions** when prompted

3. **Confirm removal** when asked

This will remove the scheduled task and any generated XML files. The application folder and source files are preserved for potential reinstallation.

## How It Works

1. **Event Monitoring**: The scheduled task listens for Windows Kernel Power events (Microsoft-Windows-Kernel-Power, event ID 105, power source change)
2. **Silent Execution**: When a power event occurs, `RunSilent.vbs` waits for PowerShell to finish. Task Scheduler queues rapid changes and runs one update at a time.
3. **Power Detection**: The VBS script launches AutoSetRefreshRate.ps1 which checks the current power status using System.Windows.Forms.SystemInformation after a two-second delay. If power stays unknown after two retries, it skips the update.
4. **Refresh Rate Selection**: 
   - On AC Power: Selects the highest available refresh rate
   - On Battery: Selects 60Hz if available, otherwise the lowest available refresh rate
5. **Display Update**: Uses the DisplayConfig module to apply the new refresh rate to all active displays

## File Structure

```
AutoRefreshRates/
├── run.bat                      # Main installer with colored output
├── uninstall.bat                # Uninstaller with user prompts
├── Readme.md                    # This file
├── lib/
│   ├── Install.ps1              # PowerShell dependency installer
│   ├── AutoSetRefreshRate.ps1   # Scheduled task entry point
│   ├── RefreshRate.ps1          # Power detection and display mode selection
│   └── RunSilent.vbs            # VBS wrapper for silent execution
└── template/
    └── template.enc             # Base64-encoded task scheduler XML template
```

## Technical Details

- **Task Name**: "Auto Refresh Rate"
- **Trigger**: Microsoft-Windows-Kernel-Power, event ID 105 in the System log
- **Execution**: wscript.exe → RunSilent.vbs → AutoSetRefreshRate.ps1
- **Power Detection**: System.Windows.Forms.SystemInformation.PowerStatus.PowerLineStatus
- **Display Management**: DisplayConfig PowerShell module (installed from PSGallery)
- **User Context**: Runs under the current user's security context (SID dynamically resolved during installation)
- **Security**: Task template is base64-encoded; placeholders replaced during installation
- **Execution Policy**: Bypass (only for the scheduled task execution)

## Troubleshooting

### Installation Issues
- **"This script requires administrator privileges"**: Right-click run.bat and select "Run as administrator"
- **PowerShell script fails**: Ensure you have an internet connection for module installation
- **Task creation fails**: Verify Windows Task Scheduler service is running (`services.msc`)
- **NuGet provider installation fails**: Check your internet connection and TLS 1.2 support

### Refresh Rate Not Changing
- **Display doesn't support multiple rates**: Check your display specifications and driver settings
- **DisplayConfig module issues**: Manually test with `Get-DisplayInfo` in PowerShell
- **Task not triggering**: Open Event Viewer and check if power events are being logged (System log, Microsoft-Windows-Kernel-Power, event ID 105)
- **Graphics drivers outdated**: Update your display adapter drivers

## Testing

### Run Windows tests from Linux

Open [Actions → Refresh rate tests](https://github.com/UmarSidiki/AutoRefreshRates/actions/workflows/test.yml), select **Run workflow**, choose a branch, then select **Run workflow** again. Open the run and expand any failed step to see the error. The workflow also runs on pull requests and pushes to `main`.

| Runner | Checks |
| --- | --- |
| Linux · PowerShell 7 | Simulates a delayed AC reading, 240 Hz selection, battery fallback, multiple displays, preview mode and driver failures. |
| Windows · Windows PowerShell 5.1 | Repeats the simulations, changes a simulated display from 60 to 240 Hz in memory using DisplayConfig, and checks that the native reader rejects an invalid device. |

Both jobs leave the runner’s display settings alone. To confirm that reconnecting a charger changes a physical panel’s refresh rate, follow the [Windows hardware check](#windows-hardware-check).

### Run locally on Linux

With PowerShell 7 installed, run the simulations from the repository root.

```bash
pwsh -NoProfile -File ./tests/RefreshRate.Tests.ps1
```

For the in-memory module test, install DisplayConfig once and run the second suite.

```bash
pwsh -NoProfile -Command 'Install-Module DisplayConfig -RequiredVersion 6.1.0 -Scope CurrentUser'
pwsh -NoProfile -File ./tests/DisplayConfig.Tests.ps1
```

### Windows hardware check

Run this in PowerShell from the installed folder to preview the current power source, available rates and target for each active display without changing settings.

```powershell
.\lib\AutoSetRefreshRate.ps1 -WhatIf -Verbose
```

To verify issue #1, open **Settings > System > Display > Advanced display**. Unplug the laptop, wait a few seconds and check the rate. Reconnect power and verify the highest reported rate returns at the same resolution. Repeat with a quick unplug/replug. If enumeration fails, the script skips that display.

## Task management

### Testing the Task Manually
1. Open Task Scheduler (`taskschd.msc`)
2. Find "Auto Refresh Rate" in the task list
3. Right-click and select "Run" to test immediately
4. Check if your refresh rate changes when switching power states

### Manual Task Management
If needed, you can manually manage the task:
1. Open Task Scheduler (`taskschd.msc`)
2. Look for "Auto Refresh Rate" task
3. Right-click to enable/disable/modify/delete as needed
4. View "History" tab to see execution logs

## Dependencies

The installer automatically installs the following:
- **NuGet Package Provider**: Required for PowerShell module installation
- **DisplayConfig Module**: PowerShell module for display management (from PSGallery)

These are installed to the current user scope and don't require system-wide changes.

## Support

For issues or questions:
1. Check the troubleshooting section above
2. Verify your system meets the requirements
3. Ensure all files are present and unmodified
4. Test the task manually in Task Scheduler
5. Check Event Viewer for power events and task execution logs

## License

This software is provided "as-is" without warranty. Use at your own risk.

## Credits

Developed by [Umar Sidiki](https://github.com/UmarSidiki)

---

**Version**: 1.0  
**Compatibility**: Windows 10/11  
**PowerShell**: 5.1+
