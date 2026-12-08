# WebBlocker

A small personal website blocker for Windows. It blocks sites by adding them to the Windows hosts file, so the block applies to every browser and app on the PC.

Built with the PowerShell that comes with Windows. Nothing else needs installing.

## Setup

```
git clone https://github.com/LukeSutton0/WebBlocker.git
cd WebBlocker
powershell -ExecutionPolicy Bypass -File .\Create-Shortcut.ps1 -Desktop
```

This creates `WebBlocker.lnk` in the folder. Add `-Desktop` and/or `-StartMenu` to put copies there too. If you move the folder, run the script again.

Changing blocks edits a system file, so Windows asks for admin rights each time you open the app.

## Using the window

Double-click `WebBlocker.lnk` (or run `powershell -ExecutionPolicy Bypass -File .\WebBlockerGui.ps1`).

- **Block a site:** type it in the box and press Enter or click **Block**. Full links work, and you can enter several at once separated by commas.
- **Pause a site:** untick it. It stays in the list but isn't blocked. Tick it again to resume.
- **Remove site:** deletes the selected site from the list (or press Delete).
- **Turn blocking off / on:** pauses or restores every block at once, keeping the list.

The bar at the top is green when blocking is on and red when it's off.

## Command line

`block.cmd` runs the same features from a terminal in this folder. In PowerShell, type `.\block` instead of `block`.

| Command | What it does |
| --- | --- |
| `block add reddit.com x.com` | Add sites and turn blocking on |
| `block remove x.com` | Remove a site from the list |
| `block pause reddit.com` | Stop blocking a site but keep it listed |
| `block resume reddit.com` | Block a paused site again |
| `block off` / `block on` | Turn all blocking off or back on |
| `block list` | Show the list, marking paused sites |
| `block status` | Show whether blocking is on |

## Good to know

- **Subdomains:** blocking `reddit.com` blocks `reddit.com` and `www.reddit.com` only. Other subdomains such as `old.reddit.com` need adding separately, because the hosts file doesn't support wildcards.
- **A newly blocked site may still load for a minute or so.** Browsers keep connections open and remember addresses, so they don't notice the block straight away. Close the tab and wait, or restart the browser. In Chrome you can also open `chrome://net-internals/#sockets` and click **Flush socket pools**.
- **Firefox:** if "DNS over HTTPS" is set to its strictest level, Firefox can get past the block. Chrome and Edge respect it.
- **Your block list** is saved in `blocklist.txt` next to the scripts. It's not tracked by git, so each machine has its own list.
- **Your own hosts file entries are left alone.** WebBlocker only edits the section between its own marker lines.
- This is a speed bump, not a lock: you can always turn it off.

## Files

| File | Purpose |
| --- | --- |
| `WebBlockerGui.ps1` | The window |
| `WebBlocker.ps1`, `block.cmd` | Command line |
| `WebBlockerCore.ps1` | Shared logic used by both |
| `Create-Shortcut.ps1` | Makes the double-click shortcut |
