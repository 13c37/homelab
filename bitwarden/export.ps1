#requires -Version 7
<#
.SYNOPSIS
  weekly password-protected export of the bitwarden vault, kept on the pc and copied to the server.
.DESCRIPTION
  -Setup asks once for the api key, the master password and an export password, stores them
  dpapi-encrypted (readable only by this windows user on this pc), registers a weekly task and
  runs a first export. without -Setup it runs one export; the scheduled task calls it that way.
  restore: bitwarden → import data → format "bitwarden (json)", file + export password.
.EXAMPLE
  pwsh -File .\bitwarden\export.ps1 -Setup
#>
[CmdletBinding()]
param(
  [switch]$Setup,
  [string]$Dest = (Join-Path $HOME 'backups\bitwarden'),   # local copy
  [string]$Copy = 'Z:\backups\bitwarden',                    # second copy on the server's media share
  [int]$Keep = 12                                            # exports kept in each place
)
$ErrorActionPreference = 'Stop'
$secrets = Join-Path $HOME '.bitwarden-export\secrets.xml'
$taskName = 'bitwarden-export'

function Get-Plain([securestring]$s) { ConvertFrom-SecureString $s -AsPlainText }

if ($Setup) {
  if (-not (Get-Command bw -ErrorAction SilentlyContinue)) { throw 'bw not found, install it first: winget install Bitwarden.CLI' }
  $s = [pscustomobject]@{
    ClientId     = Read-Host 'api key client_id (web vault → account settings → security → keys → view api key)' -AsSecureString
    ClientSecret = Read-Host 'api key client_secret' -AsSecureString
    Master       = Read-Host 'master password' -AsSecureString
    Export       = Read-Host 'export password (needed to restore; keep it outside bitwarden)' -AsSecureString
  }
  $again = Read-Host 'export password again' -AsSecureString
  if ((Get-Plain $again) -cne (Get-Plain $s.Export)) { throw 'the export passwords differ, nothing saved' }
  New-Item -ItemType Directory -Force (Split-Path $secrets) | Out-Null
  $s | Export-Clixml $secrets          # securestrings are written dpapi-encrypted

  $arg = "-NoProfile -NonInteractive -WindowStyle Hidden -File `"$PSCommandPath`" -Dest `"$Dest`" -Copy `"$Copy`" -Keep $Keep"
  $action = New-ScheduledTaskAction -Execute (Get-Command pwsh).Source -Argument $arg
  $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00
  $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 15)
  Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
  Write-Host "secrets saved to $secrets, task '$taskName' registered (sundays 12:00, runs later if the pc was off). first export:"
}

New-Item -ItemType Directory -Force $Dest | Out-Null
$log = Join-Path $Dest 'export.log'
function Write-Log([string]$m) { "$(Get-Date -Format s) $m" | Tee-Object -FilePath $log -Append }
function Remove-Old([string]$dir) {
  Get-ChildItem $dir -Filter 'bitwarden-*.json' | Sort-Object Name -Descending | Select-Object -Skip $Keep | Remove-Item
}

$file = Join-Path $Dest "bitwarden-$(Get-Date -Format yyyy-MM-dd).json"
$tmp = "$file.tmp"
$code = 0
try {
  if (-not (Test-Path $secrets)) { throw "no secrets at $secrets, run once with -Setup" }
  $s = Import-Clixml $secrets
  $env:BW_CLIENTID = Get-Plain $s.ClientId
  $env:BW_CLIENTSECRET = Get-Plain $s.ClientSecret
  $env:BW_PASSWORD = Get-Plain $s.Master

  if ((bw status | ConvertFrom-Json).status -eq 'unauthenticated') {
    bw login --apikey --quiet
    if ($LASTEXITCODE) { throw 'bw login failed' }
  }
  $env:BW_SESSION = bw unlock --passwordenv BW_PASSWORD --raw
  if ($LASTEXITCODE -or -not $env:BW_SESSION) { throw 'bw unlock failed' }
  bw sync --quiet
  if ($LASTEXITCODE) { throw 'bw sync failed' }

  bw export --format encrypted_json --password (Get-Plain $s.Export) --output $tmp --quiet
  if ($LASTEXITCODE) { throw 'bw export failed' }
  $j = Get-Content $tmp -Raw | ConvertFrom-Json
  if (-not ($j.encrypted -and $j.passwordProtected)) { throw 'export is not password-protected' }
  Move-Item -Force $tmp $file
  Remove-Old $Dest
  Write-Log "ok: $file ($((Get-Item $file).Length) bytes)"

  try {
    New-Item -ItemType Directory -Force $Copy | Out-Null
    Copy-Item -Force $file $Copy
    Remove-Old $Copy
    Write-Log "copied to $Copy"
  } catch {
    Write-Log "copy FAILED (local export is fine): $_"
    $code = 2
  }
} catch {
  Write-Log "FAILED: $_"
  $code = 1
} finally {
  Remove-Item $tmp -ErrorAction SilentlyContinue
  if (Get-Command bw -ErrorAction SilentlyContinue) { bw lock --quiet 2>$null }
  Remove-Item env:BW_* -ErrorAction SilentlyContinue
}
exit $code
