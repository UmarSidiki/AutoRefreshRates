Set WshShell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
' Get the directory where this VBS script is located
scriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
powershellPath = scriptDir & "\AutoSetRefreshRate.ps1"
command = "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File """ & powershellPath & """"
WScript.Quit WshShell.Run(command, 0, True)
