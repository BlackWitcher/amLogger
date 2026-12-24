[CmdletBinding()]
param(
  [switch]$Fpc,
  [switch]$Wsl,
  [switch]$Delphi,
  [switch]$All
)

$ErrorActionPreference = 'Stop'

if (-not ($Fpc -or $Wsl -or $Delphi -or $All)) {
  $All = $true
}
if ($All) {
  $Fpc = $true
  $Wsl = $true
  $Delphi = $true
}

$Root = Split-Path -Parent $PSScriptRoot
$BuildRoot = Join-Path $Root 'build\examples'
. (Join-Path $PSScriptRoot 'tools.ps1')

$Failed = New-Object System.Collections.Generic.List[string]

function New-CleanDirectory([string]$Path) {
  if (Test-Path -LiteralPath $Path) {
    Remove-Item -LiteralPath $Path -Recurse -Force
  }
  New-Item -ItemType Directory -Path $Path -Force | Out-Null
}

function Convert-ToWslPath([string]$WindowsPath) {
  $p = $WindowsPath -replace '\\', '/'
  if ($p -match '^([A-Za-z]):/(.*)$') {
    return '/mnt/' + $Matches[1].ToLower() + '/' + $Matches[2]
  }
  return $p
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

function Test-Warnings {
  param(
    [string]$Name,
    [string[]]$Lines
  )
  $issues = @($Lines | Where-Object {
    $_ -match '\b(Error|Fatal|Warning|Hint|Note):' -or
    $_ -match '\b(warning|note|hint|error)\(s\) issued\b'
  })
  if ($issues.Count -gt 0) {
    Write-Host (("[$Name] compiler messages detected (Error/Fatal/Warning/Hint/Note): ") + $issues.Count) -ForegroundColor Red
    $issues | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    return $false
  }
  return $true
}

function Test-FpcWindowsExamples {
  $name = 'FPC Windows ConsoleDemo'
  Write-Host ''
  Write-Host "=== $name ==="
  if (($FpcWinExe -eq '') -or (-not (Test-Path -LiteralPath $FpcWinExe))) {
    Write-Host 'fpc.exe not found. Set AMLOGGER_FPC or add fpc to PATH.' -ForegroundColor Red
    $Failed.Add($name)
    return
  }
  $out = Join-Path $BuildRoot 'fpcwin'
  New-CleanDirectory $out
  $args = @(
    '-Mdelphiunicode',
    '-B',
    "-FE$out",
    "-FU$out",
    "-Fu$(Join-Path $Root 'src')",
    (Join-Path $Root 'examples\ConsoleDemo\ConsoleDemo.lpr')
  )
  $res = Invoke-Captured -FilePath $FpcWinExe -Arguments $args
  $ok = ($res.ExitCode -eq 0) -and (Test-Warnings $name $res.Lines) -and
    (Test-Path -LiteralPath (Join-Path $out 'ConsoleDemo.exe'))
  if (-not $ok) {
    $Failed.Add($name)
  }
}

function Test-FpcWslExamples {
  $name = 'FPC WSL ConsoleDemo'
  Write-Host ''
  Write-Host "=== $name ==="
  $rootWsl = Convert-ToWslPath $Root
  $buildRel = 'build/examples/fpclinux'
  $scriptTemplate = @'
set -e
cd "__ROOT__"
rm -rf "__BUILD__"
mkdir -p "__BUILD__"
fpc -Mdelphiunicode -B -FE"__BUILD__" -FU"__BUILD__" -Fusrc examples/ConsoleDemo/ConsoleDemo.lpr
'@
  $script = $scriptTemplate.Replace('__ROOT__', $rootWsl).Replace('__BUILD__', $buildRel).Replace("`r`n", "`n")
  $res = Invoke-Captured -FilePath 'wsl.exe' -Arguments (Get-AmLoggerWslArgs $script)
  $ok = ($res.ExitCode -eq 0) -and (Test-Warnings $name $res.Lines)
  if (-not $ok) {
    if ($res.ExitCode -ne 0) {
      Write-Host ("[$name] failed with exit code " + $res.ExitCode) -ForegroundColor Red
    }
    $Failed.Add($name)
  }
}

function Test-DelphiExamples {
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
  $options = '-B -NSSystem;System.Win;Winapi -U"' + $rtl + '" -U"src" -N0"' + $out +
    '" -NO"' + $out + '" -E"' + $out + '"'
  $bat = Join-Path $out 'build.bat'
  $batContent = @(
    '@echo off',
    ('call "' + $DelphiRsvars + '"'),
    ('cd /d "' + $Root + '"'),
    ($Compiler + ' ' + $options + ' examples\ConsoleDemo\ConsoleDemo.dpr'),
    'if errorlevel 1 exit /b 1',
    ($Compiler + ' ' + $options + ' examples\VclDemo\VclDemo.dpr'),
    'if errorlevel 1 exit /b 2'
  )
  Set-Content -LiteralPath $bat -Value $batContent -Encoding Ascii
  $res = Invoke-Captured -FilePath 'cmd.exe' -Arguments @('/c', $bat)
  $ok = ($res.ExitCode -eq 0) -and (Test-Warnings $Name $res.Lines)
  if ($ok) {
    $consoleExe = Join-Path $out 'ConsoleDemo.exe'
    $vclExe = Join-Path $out 'VclDemo.exe'
    if (-not (Test-Path -LiteralPath $consoleExe)) {
      Write-Host ("[$Name] ConsoleDemo.exe not found") -ForegroundColor Red
      $ok = $false
    }
    if (-not (Test-Path -LiteralPath $vclExe)) {
      Write-Host ("[$Name] VclDemo.exe not found") -ForegroundColor Red
      $ok = $false
    }
  }
  if (-not $ok) {
    $Failed.Add($Name)
  }
}

if ($Fpc) {
  Test-FpcWindowsExamples
}

if ($Wsl) {
  Test-FpcWslExamples
}

if ($Delphi) {
  Test-DelphiExamples -Name 'Delphi Win32 examples' -SubDir 'd32' -RtlSubDir 'lib\win32\release' -Compiler 'dcc32'
  Test-DelphiExamples -Name 'Delphi Win64 examples' -SubDir 'd64' -RtlSubDir 'lib\win64\release' -Compiler 'dcc64'
}

Write-Host ''
if ($Failed.Count -eq 0) {
  Write-Host 'ALL EXAMPLES BUILT' -ForegroundColor Green
  exit 0
} else {
  Write-Host ('FAILED EXAMPLES: ' + ($Failed -join ', ')) -ForegroundColor Red
  exit 1
}
