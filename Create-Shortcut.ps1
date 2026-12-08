<#
.SYNOPSIS
    Creates a double-click shortcut that opens the WebBlocker window.
    Run once per machine after cloning (shortcuts hold absolute paths, so they aren't in the repo).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Create-Shortcut.ps1              # shortcut in this folder
    powershell -ExecutionPolicy Bypass -File .\Create-Shortcut.ps1 -Desktop     # ...and on the desktop
    powershell -ExecutionPolicy Bypass -File .\Create-Shortcut.ps1 -StartMenu   # ...and in the Start menu
#>
param(
    [switch]$Desktop,
    [switch]$StartMenu
)

$ErrorActionPreference = 'Stop'
$gui = Join-Path $PSScriptRoot 'WebBlockerGui.ps1'
if (-not (Test-Path $gui)) { throw "Can't find $gui - keep this script in the WebBlocker folder." }

$targets = @(Join-Path $PSScriptRoot 'WebBlocker.lnk')
if ($Desktop)   { $targets += Join-Path ([Environment]::GetFolderPath('Desktop')) 'WebBlocker.lnk' }
if ($StartMenu) { $targets += Join-Path ([Environment]::GetFolderPath('Programs')) 'WebBlocker.lnk' }

$shell = New-Object -ComObject WScript.Shell
foreach ($path in $targets) {
    $lnk = $shell.CreateShortcut($path)
    $lnk.TargetPath       = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $lnk.Arguments        = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$gui`""
    $lnk.WorkingDirectory = $PSScriptRoot
    $lnk.IconLocation     = "$env:SystemRoot\System32\imageres.dll,100"
    $lnk.WindowStyle      = 7   # start minimized, so no console flash
    $lnk.Description      = 'Open WebBlocker'
    $lnk.Save()
    Write-Host "Created $path"
}
