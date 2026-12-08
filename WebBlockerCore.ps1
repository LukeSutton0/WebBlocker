# Shared logic for WebBlocker.ps1 (command line) and WebBlockerGui.ps1 (window).
# Dot-source this file. Callers may set $HostsPath beforehand (used for testing).

$SystemHostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
if (-not $HostsPath) { $HostsPath = $SystemHostsPath }
$ListPath    = Join-Path $PSScriptRoot 'blocklist.txt'
$BeginMarker = '# >>> WebBlocker START (managed automatically - do not edit) >>>'
$EndMarker   = '# <<< WebBlocker END <<<'

function Get-NormalizedDomain([string]$s) {
    $d = $s.Trim().ToLowerInvariant()
    $d = $d -replace '^[a-z][a-z0-9+.-]*://', ''   # strip scheme
    $d = ($d -split '[/?#]')[0]                     # strip path/query
    $d = ($d -split ':')[0]                         # strip port
    $d = $d -replace '^www\.', ''
    $d = $d.Trim('.')
    if ($d -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { throw "'$s' doesn't look like a valid domain." }
    return $d
}

# blocklist.txt: one domain per line; a trailing "# paused" means it's kept but not blocked.
function Get-BlockEntries {
    if (-not (Test-Path $ListPath)) { return @() }
    $seen = @{}
    foreach ($line in Get-Content $ListPath) {
        $t = $line.Trim()
        if (-not $t -or $t.StartsWith('#')) { continue }
        $domain = ($t -split '\s+')[0]
        $seen[$domain] = [pscustomobject]@{ Domain = $domain; Paused = ($t -match '#\s*paused') }
    }
    return @($seen.Values | Sort-Object Domain)
}

function Save-BlockEntries($entries) {
    $lines = @($entries | Sort-Object Domain | ForEach-Object {
        if ($_.Paused) { "$($_.Domain)  # paused" } else { $_.Domain }
    })
    Set-Content -Path $ListPath -Value $lines -Encoding ASCII
}

# Domains that should actually be blocked right now (i.e. not paused).
function Get-BlockList { return @(Get-BlockEntries | Where-Object { -not $_.Paused } | ForEach-Object Domain) }

function Add-Sites([string[]]$domains) {
    $entries = @(Get-BlockEntries | Where-Object { $domains -notcontains $_.Domain })
    $entries += $domains | Select-Object -Unique | ForEach-Object { [pscustomobject]@{ Domain = $_; Paused = $false } }
    Save-BlockEntries $entries
}

function Remove-Sites([string[]]$domains) {
    Save-BlockEntries @(Get-BlockEntries | Where-Object { $domains -notcontains $_.Domain })
}

function Set-SitesPaused([string[]]$domains, [bool]$paused) {
    $entries = @(Get-BlockEntries)
    foreach ($e in $entries) { if ($domains -contains $e.Domain) { $e.Paused = $paused } }
    Save-BlockEntries $entries
}

# Re-write the hosts file after a list change, but only if blocking is currently switched on.
function Sync-Block { if (Test-BlockActive) { Enable-Block } }

function Get-HostsWithoutBlock {
    $lines = @()
    if (Test-Path $HostsPath) { $lines = @(Get-Content $HostsPath) }
    $out = New-Object System.Collections.Generic.List[string]
    $inside = $false
    foreach ($l in $lines) {
        if ($l -eq $BeginMarker) { $inside = $true; continue }
        if ($l -eq $EndMarker)   { $inside = $false; continue }
        if (-not $inside) { $out.Add($l) }
    }
    while ($out.Count -gt 0 -and [string]::IsNullOrWhiteSpace($out[$out.Count - 1])) { $out.RemoveAt($out.Count - 1) }
    return , $out
}

function Write-Hosts([System.Collections.Generic.List[string]]$lines) {
    # Retry: antivirus/DNS client occasionally holds the file open briefly.
    for ($i = 0; $i -lt 5; $i++) {
        try { [IO.File]::WriteAllLines($HostsPath, $lines, [Text.Encoding]::ASCII); break }
        catch { if ($i -eq 4) { throw }; Start-Sleep -Milliseconds 300 }
    }
    if ($HostsPath -eq $SystemHostsPath) { ipconfig /flushdns | Out-Null }
}

function Enable-Block {
    $domains = Get-BlockList
    $lines = Get-HostsWithoutBlock
    # Markers are written even with nothing to block, so "blocking is on" survives every site being paused.
    $lines.Add('')
    $lines.Add($BeginMarker)
    foreach ($d in $domains) {
        foreach ($h in @($d, "www.$d")) {
            $lines.Add("0.0.0.0 $h")
            $lines.Add(":: $h")
        }
    }
    $lines.Add($EndMarker)
    Write-Hosts $lines
}

function Disable-Block { Write-Hosts (Get-HostsWithoutBlock) }

function Test-BlockActive {
    return (Test-Path $HostsPath) -and ((Get-Content $HostsPath) -contains $BeginMarker)
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
