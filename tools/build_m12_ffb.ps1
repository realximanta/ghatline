# Compile a native x64 sidecar against Microsoft's Windows SDK already on the runner.
# No bundled drivers, downloaded source or NuGet restore.
param([Parameter(Mandatory=$true)][string]$OutputDirectory)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$out = (New-Item -ItemType Directory -Force -Path $OutputDirectory).FullName
$source = Join-Path $root "tools\windows\wheel_feedback.cpp"
$exe = Join-Path $out "GhatlineWheel.exe"
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'MSVC x64 tools not found' }
$vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'
$tempBuild = Join-Path ([System.IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $tempBuild | Out-Null
Push-Location $tempBuild
try {
  @"
@echo off
call "$vcvars" >nul || exit /b 1
cl /nologo /std:c++17 /permissive- /EHsc /MT /O2 /guard:cf /utf-8 /D_WIN32_WINNT=0x0A00 "$source" /Fe:"$exe" /link /DYNAMICBASE /NXCOMPAT /GUARD:CF user32.lib windowsapp.lib
exit /b %ERRORLEVEL%
"@ | Set-Content 'build.cmd' -Encoding ascii
  & cmd.exe /d /c build.cmd
  if ($LASTEXITCODE -ne 0 -or !(Test-Path $exe)) { throw "Wheel bridge build failed ($LASTEXITCODE)" }
  $policy = & $exe --self-test
  if ($LASTEXITCODE -ne 0 -or $policy -notcontains 'GHATLINE_M12_NATIVE_POLICY_PASS') { throw 'Wheel bridge self-test failed' }
  $policy
  & $exe --probe
  if ($LASTEXITCODE -eq 3) {
    Write-Warning "Windows Gaming Input not installed on this runner. No hardware or motor acceptance."
  } elseif ($LASTEXITCODE -ne 0) { throw "Wheel bridge read-only probe failed ($LASTEXITCODE)" }
  $global:LASTEXITCODE = 0
} finally {
  Pop-Location
  Remove-Item -Recurse -Force -LiteralPath $tempBuild
}
