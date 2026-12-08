# models.ps1 — KUHUL model backend manager
# Commands: list | start <id> | stop | status
#
# start options:
#   -Port <n>      HTTP port for llama-server (default 8080)
#   -Ctx <n>       Context window in tokens (default 4096)
#   -Grammar <f>   .gbnf file name from grammar/gbnf/ (no path, no extension)
#
# Examples:
#   .\models.ps1 start qwen-1.7b
#   .\models.ps1 start qwen-1.7b -Port 8081 -Ctx 2048
#   .\models.ps1 start qwen-1.7b -Grammar intent-fixture-v1
#   .\models.ps1 status
#   .\models.ps1 stop

param(
    [Parameter(Position=0)] [string]$Command  = "status",
    [Parameter(Position=1)] [string]$ModelId  = "",
    [string]$Port    = "8080",
    [string]$Ctx     = "4096",
    [string]$Grammar = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$PROJECT_ROOT = Split-Path -Parent $PSScriptRoot

$LLAMA_SERVER = "C:\Users\canna\.llama-win-cpu-x64\llama-server.exe"
$GRAMMAR_DIR  = Join-Path $PROJECT_ROOT "grammar\gbnf"
$STATE_FILE   = Join-Path $PROJECT_ROOT ".models-state.json"

$MODELS = @{
    "qwen-1.7b" = @{
        path   = "C:\Users\canna\.models\Qwen3-1.7B-Q4_K_M.gguf"
        ctx    = 4096
        family = "qwen3"
        note   = "primary inference target — first batch NATIVE×512"
    }
    "qwen-4b"   = @{
        path   = "C:\Users\canna\.models\Qwen3-4B-Q8_0.gguf"
        ctx    = 4096
        family = "qwen3"
        note   = ""
    }
    "gemma-1b"  = @{
        path   = "C:\Users\canna\.models\gemma-3-1B-it-QAT-Q4_0.gguf"
        ctx    = 2048
        family = "gemma3"
        note   = ""
    }
    "lfm-1.2b"  = @{
        path   = "C:\Users\canna\.models\LFM2.5-1.2B-Instruct-Q8_0.gguf"
        ctx    = 4096
        family = "lfm2"
        note   = ""
    }
}

function Read-State {
    if (Test-Path $STATE_FILE) {
        return Get-Content $STATE_FILE -Raw | ConvertFrom-Json
    }
    return $null
}

function Write-State($state) {
    $state | ConvertTo-Json -Depth 3 | Set-Content $STATE_FILE -Encoding UTF8
}

function Clear-State {
    if (Test-Path $STATE_FILE) { Remove-Item $STATE_FILE -Force }
}

function Test-ProcessAlive($pid_) {
    try {
        $p = Get-Process -Id $pid_ -ErrorAction SilentlyContinue
        return ($null -ne $p -and -not $p.HasExited)
    } catch { return $false }
}

function Test-PortListening($port_) {
    try {
        $r = Test-NetConnection -ComputerName 127.0.0.1 -Port $port_ -WarningAction SilentlyContinue -InformationLevel Quiet
        return $r
    } catch { return $false }
}

switch ($Command.ToLower()) {

    "list" {
        Write-Host ""
        Write-Host "  KUHUL local gguf models" -ForegroundColor Cyan
        Write-Host "  backend: $LLAMA_SERVER" -ForegroundColor DarkGray
        Write-Host ""
        foreach ($id in ($MODELS.Keys | Sort-Object)) {
            $m    = $MODELS[$id]
            $ok   = Test-Path $m.path
            $mark = if ($ok) { "[ok]" } else { "[missing]" }
            $col  = if ($ok) { "Green" } else { "Red" }
            $note = if ($m.note) { "  # $($m.note)" } else { "" }
            Write-Host ("  {0,-12} {1}  {2}{3}" -f $id, $mark, $m.path, $note) -ForegroundColor $col
        }
        $gbnfs = Get-ChildItem $GRAMMAR_DIR -Filter "*.gbnf" -ErrorAction SilentlyContinue
        if ($gbnfs) {
            Write-Host ""
            Write-Host "  grammars in grammar/gbnf/" -ForegroundColor Cyan
            foreach ($g in $gbnfs) {
                Write-Host ("  {0}" -f $g.Name) -ForegroundColor DarkGray
            }
        }
        Write-Host ""
    }

    "start" {
        if (-not $ModelId) { Write-Error "Usage: models.ps1 start <model-id> [-Port n] [-Ctx n] [-Grammar name]"; exit 1 }
        if (-not $MODELS.ContainsKey($ModelId)) {
            Write-Error "Unknown model '$ModelId'. Run 'models.ps1 list' to see available models."
            exit 1
        }

        $state = Read-State
        if ($state -and (Test-ProcessAlive $state.pid)) {
            Write-Host "  already running: $($state.model) on port $($state.port) (pid $($state.pid))" -ForegroundColor Yellow
            Write-Host "  run 'models.ps1 stop' first to switch models."
            exit 0
        }

        $m       = $MODELS[$ModelId]
        $ctxVal  = if ($Ctx) { [int]$Ctx } else { $m.ctx }
        $portVal = if ($Port) { $Port } else { "8080" }

        if (-not (Test-Path $m.path)) {
            Write-Error "Model file not found: $($m.path)"
            exit 1
        }

        $argv = @(
            "-m", $m.path,
            "--host", "127.0.0.1",
            "--port", $portVal,
            "--ctx-size", $ctxVal,
            "--mlock"
        )

        $grammarPath = ""
        if ($Grammar) {
            $grammarPath = Join-Path $GRAMMAR_DIR "$Grammar.gbnf"
            if (-not (Test-Path $grammarPath)) {
                Write-Error "Grammar file not found: $grammarPath"
                exit 1
            }
            $argv += @("--grammar-file", $grammarPath)
        }

        Write-Host ""
        Write-Host "  starting $ModelId on port $portVal  ctx=$ctxVal  --mlock" -ForegroundColor Cyan
        if ($Grammar) { Write-Host "  grammar: $grammarPath" -ForegroundColor DarkGray }
        Write-Host ""

        $proc = Start-Process -FilePath $LLAMA_SERVER `
                              -ArgumentList $argv `
                              -PassThru

        Start-Sleep -Milliseconds 500

        $stateObj = [PSCustomObject]@{
            model      = $ModelId
            pid        = $proc.Id
            port       = [int]$portVal
            ctx        = $ctxVal
            grammar    = $Grammar
            started_at = (Get-Date -Format "o")
            path       = $m.path
        }
        Write-State $stateObj

        Write-Host "  pid $($proc.Id)  endpoint: http://127.0.0.1:$portVal" -ForegroundColor Green
        Write-Host "  state saved to .models-state.json" -ForegroundColor DarkGray
        Write-Host ""
        Write-Host "  NOTE: llama-server needs ~5-15 seconds to load. Run 'models.ps1 status' to check." -ForegroundColor DarkGray
        Write-Host ""
    }

    "stop" {
        $state = Read-State
        if (-not $state) { Write-Host "  no running model tracked."; exit 0 }
        if (Test-ProcessAlive $state.pid) {
            Stop-Process -Id $state.pid -Force
            Write-Host "  stopped $($state.model) (pid $($state.pid))" -ForegroundColor Yellow
        } else {
            Write-Host "  process $($state.pid) already exited" -ForegroundColor DarkGray
        }
        Clear-State
        Write-Host "  state cleared." -ForegroundColor DarkGray
    }

    "status" {
        $state = Read-State
        if (-not $state) {
            Write-Host "  no model running (no state file)." -ForegroundColor DarkGray
            exit 0
        }
        $alive   = Test-ProcessAlive $state.pid
        $serving = Test-PortListening $state.port
        $col     = if ($alive) { "Green" } else { "Red" }
        Write-Host ""
        Write-Host ("  model    : {0}" -f $state.model)        -ForegroundColor $col
        Write-Host ("  pid      : {0}  alive={1}" -f $state.pid, $alive)
        Write-Host ("  port     : {0}  listening={1}" -f $state.port, $serving)
        Write-Host ("  ctx      : {0}" -f $state.ctx)
        if ($state.grammar) {
            Write-Host ("  grammar  : {0}.gbnf" -f $state.grammar) -ForegroundColor Cyan
        }
        Write-Host ("  started  : {0}" -f $state.started_at)
        Write-Host ("  path     : {0}" -f $state.path)          -ForegroundColor DarkGray
        Write-Host ""
        if (-not $alive) {
            Write-Host "  process exited — clearing state." -ForegroundColor Yellow
            Clear-State
        }
    }

    default {
        Write-Host ""
        Write-Host "  models.ps1 — KUHUL model backend manager"
        Write-Host ""
        Write-Host "  Commands:"
        Write-Host "    list                              list registered local gguf models"
        Write-Host "    start <id> [-Port n] [-Ctx n]     start llama-server with --mlock"
        Write-Host "              [-Grammar <name>]       add a .gbnf grammar constraint"
        Write-Host "    stop                              kill running server"
        Write-Host "    status                            show running model + port + grammar"
        Write-Host ""
        Write-Host "  Grammar files in grammar/gbnf/:"
        Write-Host "    intent-fixture-v1   constrains output to intent fixture envelopes"
        Write-Host "    model-edit-v1       constrains output to model-edit proposals (proposal_only)"
        Write-Host ""
        Write-Host "  Examples:"
        Write-Host "    .\models.ps1 start qwen-1.7b"
        Write-Host "    .\models.ps1 start qwen-1.7b -Grammar intent-fixture-v1"
        Write-Host "    .\models.ps1 start qwen-1.7b -Port 8081 -Ctx 512"
        Write-Host "    .\models.ps1 status"
        Write-Host "    .\models.ps1 stop"
        Write-Host ""
    }
}
