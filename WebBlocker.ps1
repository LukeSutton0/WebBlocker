<#
.SYNOPSIS
    Blocks websites by pointing them at 0.0.0.0 in the Windows hosts file.

.EXAMPLE
    .\WebBlocker.ps1 add reddit.com youtube.com   # add sites and apply the block
    .\WebBlocker.ps1 remove youtube.com           # remove a site from the list
    .\WebBlocker.ps1 pause reddit.com             # stop blocking one site but keep it listed
    .\WebBlocker.ps1 resume reddit.com            # block a paused site again
    .\WebBlocker.ps1 off                          # temporarily lift all blocks (list is kept)
    .\WebBlocker.ps1 on                           # re-apply all blocks
    .\WebBlocker.ps1 list                         # show the block list
    .\WebBlocker.ps1 status                       # show whether blocking is active
#>
param(
    [Parameter(Position = 0)]
    [ValidateSet('add', 'remove', 'pause', 'resume', 'list', 'on', 'off', 'status', 'help')]
    [string]$Command = 'help',

    [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
    [string[]]$Sites = @(),

    # Overridable for testing; defaults to the real system hosts file.
    [string]$HostsPath,

    [switch]$Elevated
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'WebBlockerCore.ps1')

# --- Relaunch as admin when we need to edit the real hosts file ---------------
$needsWrite = $Command -in 'add', 'remove', 'pause', 'resume', 'on', 'off'
if ($needsWrite -and $HostsPath -eq $SystemHostsPath -and -not (Test-IsAdmin)) {
    Write-Host 'Administrator rights needed to edit the hosts file - requesting elevation...'
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", $Command) +
               ($Sites | ForEach-Object { "`"$_`"" }) + '-Elevated'
    Start-Process powershell.exe -Verb RunAs -ArgumentList $argList
    return
}

try {
    switch ($Command) {
        'add' {
            if (-not $Sites) { throw 'Usage: WebBlocker.ps1 add <site> [site...]' }
            $new = $Sites | ForEach-Object { Get-NormalizedDomain $_ }
            Add-Sites $new
            $new | ForEach-Object { Write-Host "Added $_" }
            Enable-Block
            Write-Host "Blocking ON for $((Get-BlockList).Count) site(s)." -ForegroundColor Green
        }
        'remove' {
            if (-not $Sites) { throw 'Usage: WebBlocker.ps1 remove <site> [site...]' }
            $gone = $Sites | ForEach-Object { Get-NormalizedDomain $_ }
            $current = @(Get-BlockEntries | ForEach-Object Domain)
            foreach ($g in $gone) { if ($current -notcontains $g) { Write-Host "$g was not in the list." } else { Write-Host "Removed $g" } }
            Remove-Sites $gone
            Sync-Block
        }
        { $_ -in 'pause', 'resume' } {
            if (-not $Sites) { throw "Usage: WebBlocker.ps1 $Command <site> [site...]" }
            $targets = $Sites | ForEach-Object { Get-NormalizedDomain $_ }
            $current = @(Get-BlockEntries | ForEach-Object Domain)
            foreach ($t in $targets) {
                if ($current -notcontains $t) { Write-Host "$t is not in the list - use 'add' first." }
                else { Write-Host "$(if ($Command -eq 'pause') { 'Paused' } else { 'Resumed' }) $t" }
            }
            Set-SitesPaused $targets ($Command -eq 'pause')
            Sync-Block
        }
        'on'  { Enable-Block; Write-Host "Blocking ON for $((Get-BlockList).Count) site(s)." -ForegroundColor Green }
        'off' { Disable-Block; Write-Host 'Blocking OFF. (Block list kept - run "on" to re-enable.)' -ForegroundColor Yellow }
        'list' {
            $l = @(Get-BlockEntries)
            if ($l.Count -eq 0) { Write-Host 'Block list is empty.' }
            else { $l | ForEach-Object { Write-Host "  $($_.Domain)$(if ($_.Paused) { '  (paused)' })" } }
        }
        'status' {
            $state = if (Test-BlockActive) { 'ON' } else { 'OFF' }
            $paused = @(Get-BlockEntries | Where-Object Paused).Count
            Write-Host "Blocking is $state. $((Get-BlockList).Count) site(s) blocked, $paused paused."
        }
        default { Get-Help $PSCommandPath -Examples }
    }
}
catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
}

if ($Elevated) { Write-Host ''; Read-Host 'Press Enter to close' | Out-Null }
