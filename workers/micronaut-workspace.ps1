[CmdletBinding()]
param(
  [Parameter(Mandatory=$false)][ValidateSet('status','clone','ci','diff','commit','push')][string]$Action = 'status',
  [string]$Repository,
  [string]$Branch = 'main',
  [string]$CommitMessage,
  [switch]$Approved
)

$ErrorActionPreference = 'Stop'
$RuntimeRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$TempRoot = Join-Path $RuntimeRoot 'temp'
$RunnerRoot = 'C:\Users\canna\.knumatic\actions-runner'
$WorkspaceRoot = Join-Path $TempRoot 'workspace'

function Assert-SafePath([string]$Path) {
  $resolved = [IO.Path]::GetFullPath($Path)
  $temp = [IO.Path]::GetFullPath($TempRoot)
  if (-not $resolved.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase)) { throw "Workspace path escapes temp root: $resolved" }
  return $resolved
}

function Get-WorkspacePath {
  New-Item -ItemType Directory -Force -Path $WorkspaceRoot | Out-Null
  return Assert-SafePath $WorkspaceRoot
}

function Invoke-Runner {
  if (-not (Test-Path $RunnerRoot)) { throw "Local CI/CL runner not found: $RunnerRoot" }
  $runner = Get-ChildItem $RunnerRoot -File -Include '*.ps1','*.cmd','*.bat' | Select-Object -First 1
  if (-not $runner) { throw "No runnable CI/CL entrypoint found in $RunnerRoot" }
  & $runner.FullName
  if ($LASTEXITCODE -ne 0) { throw "CI/CL runner failed with exit code $LASTEXITCODE" }
}

switch ($Action) {
  'status' {
    [pscustomobject]@{ runtime = $RuntimeRoot; temp_workspace = $WorkspaceRoot; runner = $RunnerRoot; approved = [bool]$Approved }
  }
  'clone' {
    if (-not $Repository) { throw 'Repository is required for clone.' }
    $workspace = Get-WorkspacePath
    if ((Get-ChildItem -Force $workspace | Measure-Object).Count -gt 0) { throw "Temp workspace is not empty: $workspace" }
    git clone --branch $Branch --single-branch $Repository $workspace
    if ($LASTEXITCODE -ne 0) { throw 'Git clone failed.' }
    Write-Output $workspace
  }
  'ci' {
    if (-not (Test-Path (Join-Path (Get-WorkspacePath) '.git'))) { throw 'No cloned repository in temp workspace.' }
    Push-Location (Get-WorkspacePath); try { Invoke-Runner } finally { Pop-Location }
  }
  'diff' {
    Push-Location (Get-WorkspacePath); try { git status --short; git diff --stat; git diff } finally { Pop-Location }
  }
  'commit' {
    if (-not $Approved) { throw 'Explicit -Approved is required before commit.' }
    if (-not $CommitMessage) { throw 'CommitMessage is required.' }
    Push-Location (Get-WorkspacePath); try { git add --all; git commit -m $CommitMessage; if ($LASTEXITCODE -ne 0) { throw 'Git commit failed.' } } finally { Pop-Location }
  }
  'push' {
    if (-not $Approved) { throw 'Explicit -Approved is required before push.' }
    Push-Location (Get-WorkspacePath); try { git push; if ($LASTEXITCODE -ne 0) { throw 'Git push failed.' } } finally { Pop-Location }
  }
}
