# Tool configuration.
# Replace the placeholders below in a local copy (do not commit real paths),
# or set the environment variables AMLOGGER_FPC, AMLOGGER_DELPHI_ROOT,
# AMLOGGER_LAZBUILD, AMLOGGER_WSL_DISTRO, or add tools to PATH.

$FpcWinExe = '<Lazarus_FPC_Bin_Path>\fpc.exe'
$LazbuildExe = '<Lazarus_Bin_Path>\lazbuild.exe'
$DelphiBinPath = '<Delphi_Bin_Path>'
$WslDistro = '<WSL_Distro>'

function Test-AmLoggerPlaceholder {
  param([string]$Value)
  return [string]::IsNullOrWhiteSpace($Value) -or ($Value -match '[<>]')
}

function Find-AmLoggerTool {
  param(
    [string]$EnvName,
    [string[]]$Candidates
  )
  if ($EnvName) {
    $value = [Environment]::GetEnvironmentVariable($EnvName)
    if (-not [string]::IsNullOrWhiteSpace($value)) {
      return $value
    }
  }
  foreach ($candidate in $Candidates) {
    $cmd = Get-Command $candidate -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd -and $cmd.Source) {
      return $cmd.Source
    }
  }
  return ''
}

if (Test-AmLoggerPlaceholder $FpcWinExe) {
  $FpcWinExe = Find-AmLoggerTool -EnvName 'AMLOGGER_FPC' -Candidates @('fpc.exe', 'fpc')
}
if (Test-AmLoggerPlaceholder $LazbuildExe) {
  $LazbuildExe = Find-AmLoggerTool -EnvName 'AMLOGGER_LAZBUILD' -Candidates @('lazbuild.exe', 'lazbuild')
}
if (Test-AmLoggerPlaceholder $DelphiBinPath) {
  $DelphiRoot = [Environment]::GetEnvironmentVariable('AMLOGGER_DELPHI_ROOT')
  if ($null -eq $DelphiRoot) {
    $DelphiRoot = ''
  }
  $DelphiRoot = $DelphiRoot.Trim().TrimEnd('\', '/')
} else {
  $DelphiRoot = Split-Path -Parent $DelphiBinPath
}
$DelphiRsvars = ''
if ($DelphiRoot -ne '') {
  $DelphiRsvars = Join-Path $DelphiRoot 'bin\rsvars.bat'
}
if (Test-AmLoggerPlaceholder $WslDistro) {
  $WslDistro = [Environment]::GetEnvironmentVariable('AMLOGGER_WSL_DISTRO')
  if ($null -eq $WslDistro) {
    $WslDistro = ''
  }
  $WslDistro = $WslDistro.Trim()
}

# Optional untracked local overrides for development (variables are read after
# the defaults above): $FpcWinExe, $LazbuildExe, $DelphiRoot, $DelphiRsvars,
# $WslDistro.
$localConfig = Join-Path $PSScriptRoot 'local.tools.ps1'
if (Test-Path -LiteralPath $localConfig) {
  . $localConfig
}
if (($DelphiRsvars -eq '') -and ($DelphiRoot -ne '')) {
  $DelphiRsvars = Join-Path $DelphiRoot 'bin\rsvars.bat'
}

function Get-AmLoggerWslArgs {
  param([string]$Command)
  $result = @()
  if ($WslDistro -ne '') {
    $result += @('-d', $WslDistro)
  }
  $result += @('-e', 'sh', '-c', $Command)
  return $result
}
