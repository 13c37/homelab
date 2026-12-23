#requires -Version 7
<#
.SYNOPSIS
  weekly copy of the newest proxmox backup of every lxc to a disk in the main pc.
.DESCRIPTION
  the server keeps its backups on the same hdd as the media. this pulls the newest archive per lxc
  and the newest host config over ssh, compares sha256 on both sides, and only then deletes older
  copies. -Setup registers the weekly task and runs a first copy.
  restore: copy the archive back to the backup storage's dump folder, then see "restore" in the readme.
.EXAMPLE
  pwsh -File .\backup\pull.ps1 -Setup
#>
[CmdletBinding()]
param(
  [switch]$Setup,
  [string]$Dest = 'G:\homelab-backups',
  [string]$Server = 'pve',                              # ssh alias of the proxmox host, key login
  [string]$Source = '/mnt/hdd/backups',
  [string]$Marker = 'Z:\backups\server-copy\last-ok.txt',   # read by status/status-docker.sh
  [int]$Keep = 2                                        # archives kept per lxc
)
$ErrorActionPreference = 'Stop'
$taskName = 'homelab-backup-copy'
# full paths: another ssh in PATH (git's) reads other config and key locations
$ssh = "$env:SystemRoot\System32\OpenSSH\ssh.exe"
$scp = "$env:SystemRoot\System32\OpenSSH\scp.exe"
$opts = '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=15', '-o', 'ServerAliveInterval=30'

if ($Setup) {
  $arg = "-NoProfile -NonInteractive -WindowStyle Hidden -File `"$PSCommandPath`" -Dest `"$Dest`" -Server `"$Server`" -Source `"$Source`" -Marker `"$Marker`" -Keep $Keep"
  $action = New-ScheduledTaskAction -Execute (Get-Command pwsh).Source -Argument $arg
  $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:30
  $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 2)
  Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
  Write-Host "task '$taskName' registered (sundays 12:30, runs later if the pc was off). first copy:"
}

New-Item -ItemType Directory -Force $Dest | Out-Null
$log = Join-Path $Dest 'copy.log'
function Write-Log([string]$m) { "$(Get-Date -Format s) $m" | Tee-Object -FilePath $log -Append }
function Invoke-Server([string]$cmd) {
  $out = & $ssh @opts $Server $cmd
  if ($LASTEXITCODE) { throw "ssh failed ($LASTEXITCODE): $cmd" }
  $out
}

$code = 0
$tmp = $null
try {
  # finished archives only: vzdump writes to another name and renames at the end
  $all = @(Invoke-Server "cd '$Source' && find dump host -maxdepth 1 -name '*.tar.zst' -printf '%s %p\n'") | ForEach-Object {
    $size, $path = $_ -split ' ', 2
    $name = Split-Path $path -Leaf
    # the dates in the names sort correctly as text
    if ($name -match '^(vzdump-lxc-\d+|pve-host-config)-[\d_-]+\.tar\.zst$') {
      [pscustomobject]@{ Set = $Matches[1]; Name = $name; Path = $path; Size = [long]$size }
    }
  }
  $newest = $all | Group-Object Set | ForEach-Object { $_.Group | Sort-Object Name | Select-Object -Last 1 }
  if (-not ($newest | Where-Object Set -Like 'vzdump-*')) { throw "no lxc backups found in $Source" }

  foreach ($b in $newest) {
    $file = Join-Path $Dest $b.Name
    if (-not (Test-Path $file)) {
      $free = (Get-PSDrive (Split-Path $Dest -Qualifier).TrimEnd(':')).Free
      if ($free -lt $b.Size + 20GB) { throw "not enough space on $Dest for $($b.Name)" }
      $tmp = "$file.tmp"
      & $scp @opts -q "${Server}:$Source/$($b.Path)" $tmp
      if ($LASTEXITCODE) { throw "scp failed: $($b.Name)" }
      $want = (Invoke-Server "sha256sum '$Source/$($b.Path)'").Split(' ')[0]
      if ((Get-FileHash $tmp -Algorithm SHA256).Hash -ne $want) { throw "checksum differs: $($b.Name)" }
      Move-Item $tmp $file
      Write-Log "ok: $($b.Name) ($([math]::Round($b.Size / 1GB, 2)) gb, sha256 matches)"
    } else {
      Write-Log "already here: $($b.Name)"
    }
    Get-ChildItem $Dest -Filter "$($b.Set)-*.tar.zst" | Sort-Object Name -Descending |
      Select-Object -Skip $Keep | Remove-Item
  }

  try {
    New-Item -ItemType Directory -Force (Split-Path $Marker) | Out-Null
    Set-Content $Marker (($newest | Where-Object Set -Like 'vzdump-*').Name -join "`n")
  } catch {
    Write-Log "marker FAILED (the copy itself is fine): $_"
    $code = 2
  }
} catch {
  Write-Log "FAILED: $_"
  $code = 1
} finally {
  if ($tmp) { Remove-Item $tmp -ErrorAction SilentlyContinue }
}
exit $code
