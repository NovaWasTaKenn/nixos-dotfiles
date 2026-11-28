<#
.SYNOPSIS
  Sync Windows VS Code configuration with this repo.

.DESCRIPTION
  Deliberately NOT wired into nixos-rebuild. Nix cannot own files on the
  Windows side, and VS Code rewrites its own settings.json at runtime, so
  pushing on every rebuild just fights the editor. This runs when you ask it to.

  Two directions:
    Apply  (default)  repo -> %APPDATA%\Code\User, plus missing extensions
    Export (-Export)  %APPDATA%\Code\User -> repo, ready to commit

  Edit settings in the VS Code UI as usual, then -Export and commit.

.PARAMETER Export
  Pull the live Windows config back into the repo instead of pushing.

.PARAMETER SkipExtensions
  Only sync the JSON files. Useful when `code` is slow or offline.

.PARAMETER WhatIf
  Report what would change without touching anything.

.EXAMPLE
  .\bootstrap.ps1
  .\bootstrap.ps1 -Export
  .\bootstrap.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
  [switch]$Export,
  [switch]$SkipExtensions
)

$ErrorActionPreference = 'Stop'

$RepoDir  = Join-Path $PSScriptRoot 'vscode'
$UserDir  = Join-Path $env:APPDATA 'Code\User'
$ExtFile  = Join-Path $RepoDir 'extensions.txt'
$JsonFiles = @('settings.json', 'keybindings.json', 'mcp.json', 'chatLanguageModels.json')

function Get-CodeCli {
  # The Store/user install is not always on PATH when this runs from a UNC path.
  $candidates = @(
    'code',
    (Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin\code.cmd'),
    'C:\Program Files\Microsoft VS Code\bin\code.cmd'
  )
  foreach ($c in $candidates) {
    $cmd = Get-Command $c -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
  }
  return $null
}

# --- JSON files ------------------------------------------------------------

if ($Export) {
  Write-Host "Exporting Windows VS Code config -> repo" -ForegroundColor Cyan
  foreach ($f in $JsonFiles) {
    $src = Join-Path $UserDir $f
    $dst = Join-Path $RepoDir $f
    if (-not (Test-Path $src)) { Write-Host "  skip    $f (absent on Windows)"; continue }
    if ((Test-Path $dst) -and -not (Compare-Object (Get-Content $src) (Get-Content $dst))) {
      Write-Host "  same    $f"
      continue
    }
    if ($PSCmdlet.ShouldProcess($dst, 'overwrite from Windows')) {
      Copy-Item $src $dst -Force
      Write-Host "  updated $f" -ForegroundColor Green
    }
  }
}
else {
  Write-Host "Applying repo -> Windows VS Code config" -ForegroundColor Cyan
  if (-not (Test-Path $UserDir)) {
    if ($PSCmdlet.ShouldProcess($UserDir, 'create')) { New-Item -ItemType Directory -Path $UserDir -Force | Out-Null }
  }
  foreach ($f in $JsonFiles) {
    $src = Join-Path $RepoDir $f
    $dst = Join-Path $UserDir $f
    if (-not (Test-Path $src)) { Write-Host "  skip    $f (not in repo)"; continue }
    if ((Test-Path $dst) -and -not (Compare-Object (Get-Content $src) (Get-Content $dst))) {
      Write-Host "  same    $f"
      continue
    }
    # Keep one backup of whatever VS Code last wrote, so an apply is reversible.
    if (Test-Path $dst) {
      if ($PSCmdlet.ShouldProcess($dst, 'back up then overwrite')) {
        Copy-Item $dst "$dst.bak" -Force
        Copy-Item $src $dst -Force
        Write-Host "  updated $f (previous kept as $f.bak)" -ForegroundColor Green
      }
    }
    elseif ($PSCmdlet.ShouldProcess($dst, 'create')) {
      Copy-Item $src $dst -Force
      Write-Host "  created $f" -ForegroundColor Green
    }
  }
}

# --- Extensions ------------------------------------------------------------

if ($SkipExtensions) {
  Write-Host "Skipping extensions (-SkipExtensions)."
  return
}

$code = Get-CodeCli
if (-not $code) {
  Write-Warning "VS Code CLI not found - extensions not synced. Re-run with -SkipExtensions to silence."
  return
}

# code.cmd is a batch file, and cmd.exe refuses a UNC working directory -- which
# is exactly where this script lives when run from the WSL repo. Everything
# below therefore runs from a local path.
Push-Location $env:TEMP
try {

Write-Host "Reading installed extensions..." -ForegroundColor Cyan
$installed = @(& $code --list-extensions 2>$null | Where-Object { $_ })

if ($Export) {
  $sorted = $installed | Sort-Object -Unique
  if ((Test-Path $ExtFile) -and -not (Compare-Object $sorted (Get-Content $ExtFile))) {
    Write-Host "  same    extensions.txt ($($sorted.Count))"
  }
  elseif ($PSCmdlet.ShouldProcess($ExtFile, 'overwrite from Windows')) {
    $sorted | Set-Content $ExtFile
    Write-Host "  updated extensions.txt ($($sorted.Count))" -ForegroundColor Green
  }
  return
}

if (-not (Test-Path $ExtFile)) { Write-Warning "No extensions.txt in repo."; return }

$wanted  = @(Get-Content $ExtFile | Where-Object { $_ -and -not $_.StartsWith('#') })
# Marketplace IDs are case-insensitive; compare lowered to avoid false installs.
$have    = @($installed | ForEach-Object { $_.ToLowerInvariant() })
$missing = @($wanted | Where-Object { $have -notcontains $_.ToLowerInvariant() })
$extra   = @($installed | Where-Object { $wanted.ToLowerInvariant() -notcontains $_.ToLowerInvariant() })

if ($missing.Count -eq 0) {
  Write-Host "  all $($wanted.Count) extensions present"
}
foreach ($ext in $missing) {
  if ($PSCmdlet.ShouldProcess($ext, 'install extension')) {
    Write-Host "  installing $ext" -ForegroundColor Yellow
    & $code --install-extension $ext --force 2>&1 | Out-Null
  }
}

# Reported, never removed: uninstalling something you installed deliberately
# would be a nasty surprise. Run -Export to adopt them into the repo.
foreach ($ext in $extra) {
  Write-Host "  extra   $ext (installed but not in repo)" -ForegroundColor DarkGray
}

}
finally { Pop-Location }
