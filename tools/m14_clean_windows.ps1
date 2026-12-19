# Only a fresh, disposable GitHub-hosted Windows runner. Does NOT delete player saves.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Archive,
    [Parameter(Mandatory=$true)][string]$Source,
    [Parameter(Mandatory=$true)][string]$ArchiveDigest
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or $env:RUNNER_OS -ne 'Windows') {
    throw 'Run this clean-install test only on an ephemeral GitHub-hosted Windows runner.'
}
if ($ArchiveDigest -notmatch '^[a-fA-F0-9]{64}$' -or (Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash -ne $ArchiveDigest) {
    throw 'Downloaded ZIP does not match the digest recorded by the upload job.'
}
$root = Join-Path $env:RUNNER_TEMP ("M14 clean install " + [guid]::NewGuid())
$profileDir = Join-Path ([Environment]::GetFolderPath('ApplicationData')) 'Godot\app_userdata\GHATLINE'
if (Test-Path -LiteralPath $profileDir) { throw 'Existing GHATLINE profile; refusing to run.' }
New-Item -ItemType Directory -Path $root | Out-Null
$tool = Join-Path $PSScriptRoot 'm14_package.py'
function Expand-Candidate([string]$name) {
    $where = Join-Path $root $name
    & python $tool extract $Archive $where --source $Source | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'Staging or package verification failed.' }
    return $where
}
function Test-Boot([string]$directory, [string]$expected, [string]$label) {
    $log = Join-Path $root "$label.log"
    $exe = Join-Path $directory 'Ghatline.exe'
    # Set cwd to an empty non-install location: .pck must resolve next to the EXE.
    $argsText = '--headless --fixed-fps 60 --log-file "' + $log + '" -- --smoke --m14-check-profile'
    $proc = Start-Process -FilePath $exe -ArgumentList $argsText -WorkingDirectory $root -PassThru
    if (-not $proc.WaitForExit(90000)) { $proc.Kill(); throw "$label timed out" }
    if ($proc.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $log)) { throw "$label failed: $($proc.ExitCode)" }
    $lines = Get-Content -LiteralPath $log
    $lines | Out-Host
    if (-not ($lines -match '^GHATLINE_SMOKE ') -or $lines -notcontains $expected -or $lines -match '^(SCRIPT ERROR|ERROR):') {
        throw "$label did not complete driving smoke with expected saved state"
    }
}
$a = Expand-Candidate 'First copy'
Test-Boot $a 'GHATLINE_M14_LOADED generation=0 jobs=0' 'fresh'
if (-not (Test-Path -LiteralPath $profileDir)) { throw 'Expected user:// to be outside the game installation.' }
# Seed a valid schema-v1 career like a previous copy; relaunch from a NEW install.
# Never touch a user machine. This does not claim a real upgrade from an older binary.
$save = Join-Path $profileDir 'm10_career.json'
$fixture = '{"version":1,"generation":19,"wallet":127000,"jobs":2,"services":0,"fines":0,"fuel":0,"owned":{"kaveri":true},"rides":{},"awards":{},"garage":{},"fuel_fraction":0}'
[IO.File]::WriteAllText($save, $fixture, [Text.UTF8Encoding]::new($false))
$before = (Get-FileHash -LiteralPath $save).Hash
$b = Expand-Candidate 'Second copy with spaces'
Test-Boot $b 'GHATLINE_M14_LOADED generation=19 jobs=2' 'reinstall'
if ((Get-FileHash -LiteralPath $save).Hash -ne $before) { throw 'Relaunch changed the existing career save.' }
foreach ($dir in @($a, $b)) {
    & python $tool verify $dir --source $Source
    if ($LASTEXITCODE -ne 0) { throw 'Game modified its install folder.' }
}
& (Join-Path $b 'GhatlineWheel.exe') --self-test
if ($LASTEXITCODE -ne 0) { throw 'Packaged native wheel helper self-test failed.' }
Write-Output "GHATLINE_M14_WINDOWS_PASS: downloaded artifact SHA256 $ArchiveDigest; clean boot, reinstall, pre-existing career load and preservation"
