[CmdletBinding()]
param(
  [switch]$Delphi,
  [switch]$Lazarus,
  [switch]$All
)

$ErrorActionPreference = 'Stop'

if (-not ($Delphi -or $Lazarus -or $All)) {
  $All = $true
}
if ($All) {
  $Delphi = $true
  $Lazarus = $true
}

$Root = Split-Path -Parent $PSScriptRoot
$BuildRoot = Join-Path $Root 'build\packages'
. (Join-Path $PSScriptRoot 'tools.ps1')

$Failed = New-Object System.Collections.Generic.List[string]

function New-CleanDirectory([string]$Path) {
  if (Test-Path -LiteralPath $Path) {
    Remove-Item -LiteralPath $Path -Recurse -Force
  }
  New-Item -ItemType Directory -Path $Path -Force | Out-Null
}

function Invoke-Captured {
  param(
    [string]$FilePath,
    [string[]]$Arguments
  )
  $lines = @()
  & $FilePath @Arguments 2>&1 | ForEach-Object {
    $text = $_.ToString()
    Write-Host $text
    $lines += $text
  }
  return [pscustomobject]@{
    ExitCode = $LASTEXITCODE
    Lines = $lines
  }
}

function Test-Diagnostics {
  param(
    [string]$Name,
    [string[]]$Lines
  )

  # Служебные строки инструментов (чтение fpc.cfg, старт lazbuild/lazarus)
  # не являются диагностикой компилятора и отфильтровываются.
  $isFpcCfgHint = {
    param([string]$Line)
    $Line -match '^Hint: \((11030|11031)\) (Start|End) of reading config file\b'
  }
  $isToolHint = {
    param([string]$Line)
    $Line -match '^Hint: \((lazbuild|lazarus)\)'
  }

  $serviceHintCount = @($Lines | Where-Object { & $isFpcCfgHint $_ }).Count
  $issues = New-Object System.Collections.Generic.List[string]

  foreach ($line in $Lines) {
    if ((& $isFpcCfgHint $line) -or (& $isToolHint $line)) {
      continue
    }

    if ($line -match '^\(\d+\)\s+(\d+)\s+(warning|note|hint)\(s\)\s+issued\s*$') {
      $count = [int]$Matches[1]
      $kind = $Matches[2]
      if ($kind -eq 'hint') {
        $count -= $serviceHintCount
      }
      if ($count -gt 0) {
        $issues.Add($line)
      }
      continue
    }

    if ($line -match '\b(Error|Fatal|Warning|Hint|Note):') {
      $issues.Add($line)
    }
  }

  if ($issues.Count -gt 0) {
    Write-Host (("[$Name] compiler diagnostics detected (Error/Fatal/Warning/Hint/Note): ") + $issues.Count) -ForegroundColor Red
    $issues | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    return $false
  }
  return $true
}

function Test-DelphiPackage {
  param(
    [string]$Name,
    [string]$SubDir,
    [string]$RtlSubDir,
    [string]$Compiler
  )
  Write-Host ''
  Write-Host "=== $Name ==="
  if (($DelphiRoot -eq '') -or (-not (Test-Path -LiteralPath $DelphiRsvars))) {
    Write-Host 'Delphi rsvars.bat not found. Set AMLOGGER_DELPHI_ROOT to the Delphi installation directory.' -ForegroundColor Red
    $Failed.Add($Name)
    return
  }
  $out = Join-Path $BuildRoot $SubDir
  New-CleanDirectory $out
  $rtl = Join-Path $DelphiRoot $RtlSubDir
  $options = '-B -NSSystem;System.Win;Winapi -U"' + $rtl + '" -N0"' + $out +
    '" -NO"' + $out + '" -LE"' + $out + '" -LN"' + $out + '" -E"' + $out + '"'
  $bat = Join-Path $out 'build.bat'
  $batContent = @(
    '@echo off',
    ('call "' + $DelphiRsvars + '"'),
    ('cd /d "' + (Join-Path $Root 'packages\Delphi') + '"'),
    ($Compiler + ' ' + $options + ' dclAmLogger.dpk')
  )
  Set-Content -LiteralPath $bat -Value $batContent -Encoding Ascii
  $res = Invoke-Captured -FilePath 'cmd.exe' -Arguments @('/c', $bat)
  $ok = ($res.ExitCode -eq 0) -and (Test-Diagnostics $Name $res.Lines)
  if ($ok) {
    $bpl = Join-Path $out 'dclAmLogger.bpl'
    if (-not (Test-Path -LiteralPath $bpl)) {
      Write-Host ("[$Name] dclAmLogger.bpl not found") -ForegroundColor Red
      $ok = $false
    }
  }
  if (-not $ok) {
    $Failed.Add($Name)
  }
}

function Test-LazarusPackage {
  $name = 'Lazarus package (x86_64-win64)'
  Write-Host ''
  Write-Host "=== $name ==="
  if (($LazbuildExe -eq '') -or (-not (Test-Path -LiteralPath $LazbuildExe))) {
    Write-Host 'lazbuild.exe not found. Set AMLOGGER_LAZBUILD or add lazbuild to PATH.' -ForegroundColor Red
    $Failed.Add($name)
    return
  }
  $out = Join-Path $BuildRoot 'lazarus'
  if (Test-Path -LiteralPath $out) {
    Remove-Item -LiteralPath $out -Recurse -Force
  }
  New-Item -ItemType Directory -Path $out -Force | Out-Null
  $lpk = Join-Path $Root 'packages\Lazarus\amLoggerPkg.lpk'
  Push-Location $out
  try {
    $res = Invoke-Captured -FilePath $LazbuildExe -Arguments @($lpk)
  } finally {
    Pop-Location
  }
  $ok = ($res.ExitCode -eq 0) -and (Test-Diagnostics $name $res.Lines)
  if ($ok) {
    $ppu = Join-Path $out 'x86_64-win64\amLogger.ppu'
    if (-not (Test-Path -LiteralPath $ppu)) {
      Write-Host ("[$name] amLogger.ppu not found: " + $ppu) -ForegroundColor Red
      $ok = $false
    }
  }
  if (-not $ok) {
    $Failed.Add($name)
  }
}

if ($Delphi) {
  Test-DelphiPackage -Name 'Delphi dcc32 package' -SubDir 'delphi32' -RtlSubDir 'lib\win32\release' -Compiler 'dcc32'
  Test-DelphiPackage -Name 'Delphi dcc64 package' -SubDir 'delphi64' -RtlSubDir 'lib\win64\release' -Compiler 'dcc64'
}

if ($Lazarus) {
  Test-LazarusPackage
}

Write-Host ''
if ($Failed.Count -eq 0) {
  Write-Host 'ALL PACKAGES BUILT' -ForegroundColor Green
  exit 0
} else {
  Write-Host ('FAILED PACKAGES: ' + ($Failed -join ', ')) -ForegroundColor Red
  exit 1
}
