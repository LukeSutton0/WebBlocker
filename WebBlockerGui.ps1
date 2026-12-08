# WebBlocker window. Launch via "WebBlocker.lnk" (or: powershell -WindowStyle Hidden -File WebBlockerGui.ps1)
param([string]$HostsPath)   # override for testing only

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'WebBlockerCore.ps1')

# Editing the hosts file needs admin, so relaunch elevated (hidden console) if necessary.
if ($HostsPath -eq $SystemHostsPath -and -not (Test-IsAdmin)) {
    Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSCommandPath`"")
    return
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$font = New-Object System.Drawing.Font('Segoe UI', 10)

$form = New-Object System.Windows.Forms.Form -Property @{
    Text = 'WebBlocker'; Size = New-Object System.Drawing.Size(400, 500)
    StartPosition = 'CenterScreen'; Font = $font; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false
}

$status = New-Object System.Windows.Forms.Label -Property @{
    Location = '15,15'; Size = '355,40'; TextAlign = 'MiddleCenter'
    Font = New-Object System.Drawing.Font('Segoe UI', 13, [System.Drawing.FontStyle]::Bold)
    ForeColor = 'White'
}

$siteBox = New-Object System.Windows.Forms.TextBox -Property @{ Location = '15,70'; Size = '260,27' }
$addBtn = New-Object System.Windows.Forms.Button -Property @{ Location = '285,68'; Size = '85,29'; Text = 'Block' }


# Checkbox list: ticked = blocked, unticked = paused (kept in the list but not blocked).
$list = New-Object System.Windows.Forms.CheckedListBox -Property @{
    Location = '15,110'; Size = '355,250'; IntegralHeight = $false; CheckOnClick = $true
}

$removeBtn = New-Object System.Windows.Forms.Button -Property @{ Location = '15,370'; Size = '170,32'; Text = 'Remove site' }
$toggleBtn = New-Object System.Windows.Forms.Button -Property @{ Location = '200,370'; Size = '170,32' }

$hint = New-Object System.Windows.Forms.Label -Property @{
    Location = '15,408'; Size = '355,34'; ForeColor = 'Gray'
    Font = New-Object System.Drawing.Font('Segoe UI', 8)
    Text = "Untick a site to pause it, tick it again to resume.`r`nRestart your browser if a blocked site still loads."
}

$script:refreshing = $false

function Update-Status {
    $entries = @(Get-BlockEntries)
    $paused = @($entries | Where-Object Paused).Count
    $active = $entries.Count - $paused
    if (Test-BlockActive) {
        $status.Text = "Blocking ON  ($active blocked" + $(if ($paused) { ", $paused paused)" } else { ')' })
        $status.BackColor = 'SeaGreen'; $toggleBtn.Text = 'Turn blocking off'
    } else {
        $status.Text = 'Blocking OFF (all sites)'; $status.BackColor = 'IndianRed'
        $toggleBtn.Text = 'Turn blocking on'
    }
}

function Update-View {
    $script:refreshing = $true
    $list.BeginUpdate(); $list.Items.Clear()
    foreach ($e in Get-BlockEntries) { [void]$list.Items.Add($e.Domain, -not $e.Paused) }
    $list.EndUpdate()
    $script:refreshing = $false
    Update-Status
}

function Show-Error($msg) { [void][System.Windows.Forms.MessageBox]::Show($msg, 'WebBlocker', 'OK', 'Warning') }

function Invoke-Safely([scriptblock]$action) {
    try { & $action } catch { Show-Error $_.Exception.Message }
    Update-View
}

$addSites = {
    Invoke-Safely {
        $new = @($siteBox.Text -split '[\s,]+' | Where-Object { $_ } | ForEach-Object { Get-NormalizedDomain $_ })
        if (-not $new) { return }
        Add-Sites $new
        Enable-Block
        $siteBox.Clear()
    }
}

$addBtn.Add_Click($addSites)
$siteBox.Add_KeyDown({ if ($_.KeyCode -eq 'Enter') { $_.SuppressKeyPress = $true; & $addSites } })

# Ticking/unticking pauses or resumes that one site.
$list.Add_ItemCheck({
    if ($script:refreshing) { return }
    $ev = $_   # inside catch, $_ becomes the error
    $domain = "$($list.Items[$ev.Index])"
    try {
        Set-SitesPaused @($domain) ($ev.NewValue -ne 'Checked')
        Sync-Block
        Update-Status
    } catch {
        $ev.NewValue = $ev.CurrentValue
        Show-Error $_.Exception.Message
    }
})

$removeBtn.Add_Click({
    Invoke-Safely {
        if ($null -eq $list.SelectedItem) { Show-Error 'Select a site in the list first.'; return }
        Remove-Sites @("$($list.SelectedItem)")
        Sync-Block
    }
})
$list.Add_KeyDown({ if ($_.KeyCode -eq 'Delete') { $removeBtn.PerformClick() } })

$toggleBtn.Add_Click({
    Invoke-Safely { if (Test-BlockActive) { Disable-Block } else { Enable-Block } }
})

$form.Controls.AddRange(@($status, $siteBox, $addBtn, $list, $removeBtn, $toggleBtn, $hint))
$form.Add_Shown({ $siteBox.Focus() })
Update-View
[void]$form.ShowDialog()
