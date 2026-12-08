# kuhul-dev.ps1 — KUHUL Intelligence Hub process orchestrator
#
# Launches three processes that form the local KUHUL dev stack:
#   1. llama-server   (via models.ps1 — GGUF inference backend)
#   2. MCP HTTP server (node base44/mcp/http-server.mjs)  port 8787
#   3. React dev server (npm run dev)                      port 5173
#   4. Gate server    (node one-liner)                     port 9039
#
# Commands:
#   .\kuhul-dev.ps1 start                     start all four
#   .\kuhul-dev.ps1 start -Model qwen-4b      choose inference model
#   .\kuhul-dev.ps1 start -Ctx 8192           extended context window
#   .\kuhul-dev.ps1 start -SkipModel          MCP + React + Gate only (model already up)
#   .\kuhul-dev.ps1 stop                      stop MCP + React + Gate
#   .\kuhul-dev.ps1 status                    print health of all processes
#   .\kuhul-dev.ps1 gate [-Prompt "..."]      wait for user Continue / Stop click
#
# Session gate (for long coding sessions):
#   The Gate server runs at http://127.0.0.1:9039 and exposes:
#     GET  /gate?session=X&prompt=Y   HTML page with Continue / Stop buttons
#     POST /gate?session=X&decision=continue|stop   records the user's decision
#     GET  /poll?session=X            JSON { decision: "continue"|"stop"|"pending" }
#
#   From server.mjs or any script:
#     $r = Invoke-RestMethod "http://127.0.0.1:9039/poll?session=main"
#     if ($r.decision -eq "stop") { ... }
#
#   Or block until the user clicks:
#     .\kuhul-dev.ps1 gate -Prompt "Continue large edit batch?"
#     exits 0 (continue) or 1 (stop)

param(
    [Parameter(Position=0)] [string]$Command   = "status",
    [string]$Model     = "qwen-1.7b",
    [string]$Ctx       = "4096",
    [string]$McpPort   = "8787",
    [string]$ReactPort = "5173",
    [string]$GatePort  = "9039",
    [string]$Prompt    = "Continue this long operation?",
    [switch]$SkipModel
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$PROJECT_ROOT = Split-Path -Parent $PSScriptRoot

$STATE_FILE = Join-Path $PROJECT_ROOT ".kuhul-dev-state.json"
$ROOT       = $PROJECT_ROOT
$LOG_DIR    = Join-Path $ROOT "logs"
$MCP_LOG    = Join-Path $LOG_DIR "mcp-http.log"
$REACT_LOG  = Join-Path $LOG_DIR "react-dev.log"
$GATE_LOG   = Join-Path $LOG_DIR "gate.log"

# ── Helpers ──────────────────────────────────────────────────────────────────

function Save-State($state) {
    $state | ConvertTo-Json -Depth 4 | Set-Content $STATE_FILE -Encoding UTF8
}

function Load-State {
    if (Test-Path $STATE_FILE) {
        $raw = Get-Content $STATE_FILE -Raw | ConvertFrom-Json
        return @{
            mcpPid   = [int]($raw.mcpPid   ?? 0)
            reactPid = [int]($raw.reactPid ?? 0)
            gatePid  = [int]($raw.gatePid  ?? 0)
            modelPid = [int]($raw.modelPid ?? 0)
        }
    }
    return @{ mcpPid = 0; reactPid = 0; gatePid = 0; modelPid = 0 }
}

function Pid-Running([int]$pid) {
    if ($pid -le 0) { return $false }
    return $null -ne (Get-Process -Id $pid -ErrorAction SilentlyContinue)
}

function Stop-Pid([int]$pid, [string]$name) {
    if ($pid -gt 0 -and (Pid-Running $pid)) {
        Stop-Process -Id $pid -Force -ErrorAction SilentlyContinue
        Write-Host "  stopped $name (pid $pid)"
    } else {
        Write-Host "  $name not running"
    }
}

function Ensure-LogDir { $null = New-Item -ItemType Directory -Path $LOG_DIR -Force }

function Status-Line([int]$pid, [string]$label, [string]$url) {
    if (Pid-Running $pid) {
        Write-Host ("  [UP]   {0,-22} pid {1,-7}  {2}" -f $label, $pid, $url)
    } else {
        Write-Host ("  [DOWN] {0,-22} not running" -f $label)
    }
}

# ── Gate server script (written to temp and launched as node child) ───────────

function Start-Gate([int]$port) {
    $script = @"
const http = require('http');
const decisions = {};
const server = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://localhost');
  const session = url.searchParams.get('session') || 'main';
  if (url.pathname === '/gate' && req.method === 'GET') {
    const prompt = decodeURIComponent(url.searchParams.get('prompt') || 'Continue this long operation?');
    res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
    res.end([
      '<!DOCTYPE html><html><head><meta charset=utf-8>',
      '<style>body{font:1.1em/1.6 system-ui,sans-serif;padding:2em;background:#0d1117;color:#e6edf3}',
      'h2{color:#a78bfa}button{padding:.6em 2.4em;font-size:1em;border:0;border-radius:6px;cursor:pointer;margin-top:.8em}',
      '.go{background:#22c55e;color:#fff}.stop{background:#ef4444;color:#fff}</style></head>',
      '<body><h2>KUHUL Session Gate</h2><p>' + prompt + '</p>',
      '<form method=POST action="/gate?session=' + session + '&decision=continue"><button class=go>Continue</button></form>',
      '<form method=POST action="/gate?session=' + session + '&decision=stop"><button class=stop>Stop</button></form>',
      '</body></html>'
    ].join(''));
  } else if (url.pathname === '/gate' && req.method === 'POST') {
    const decision = url.searchParams.get('decision') === 'continue' ? 'continue' : 'stop';
    decisions[session] = decision;
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ decision, session, timestamp: Date.now() }));
  } else if (url.pathname === '/poll') {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ decision: decisions[session] || 'pending', session }));
  } else {
    res.writeHead(404); res.end('not found');
  }
});
server.listen($port, '127.0.0.1', () => process.stderr.write('Gate on http://127.0.0.1:$port\n'));
"@
    $tmpJs = Join-Path $env:TEMP "kuhul-gate-$port.js"
    Set-Content $tmpJs $script -Encoding UTF8
    $proc = Start-Process "node" -ArgumentList $tmpJs `
        -RedirectStandardError $GATE_LOG -WindowStyle Hidden -PassThru
    return $proc.Id
}

# ── Commands ─────────────────────────────────────────────────────────────────

switch ($Command.ToLower()) {

    "start" {
        Ensure-LogDir
        $state = Load-State

        # 1. llama-server via models.ps1
        if ($SkipModel) {
            Write-Host "  skipping model start (-SkipModel)"
        } else {
            Write-Host "  starting llama-server: $Model ctx=$Ctx"
            & (Join-Path $PSScriptRoot "models.ps1") start $Model -Ctx $Ctx
        }

        # 2. MCP HTTP server
        if (Pid-Running $state.mcpPid) {
            Write-Host "  MCP HTTP already running (pid $($state.mcpPid))"
        } else {
            $env:KNUMATIC_MCP_PORT = $McpPort
            $p = Start-Process "node" `
                -ArgumentList (Join-Path $ROOT "base44\mcp\http-server.mjs") `
                -RedirectStandardError $MCP_LOG -WindowStyle Hidden -PassThru
            $state.mcpPid = $p.Id
            Write-Host "  MCP HTTP started — pid $($p.Id)  http://127.0.0.1:$McpPort/mcp"
        }

        # 3. React dev server
        if (Pid-Running $state.reactPid) {
            Write-Host "  React dev already running (pid $($state.reactPid))"
        } else {
            $p = Start-Process "npm" `
                -ArgumentList "run", "dev", "--", "--port", $ReactPort `
                -WorkingDirectory $ROOT `
                -RedirectStandardOutput $REACT_LOG -WindowStyle Hidden -PassThru
            $state.reactPid = $p.Id
            Write-Host "  React dev started  — pid $($p.Id)  http://localhost:$ReactPort"
        }

        # 4. Gate server
        if (Pid-Running $state.gatePid) {
            Write-Host "  Gate already running (pid $($state.gatePid))"
        } else {
            $gid = Start-Gate $GatePort
            $state.gatePid = $gid
            Write-Host "  Gate started       — pid $gid  http://127.0.0.1:$GatePort/gate?session=main"
        }

        Save-State $state
        Write-Host ""
        Write-Host "Stack ready. To pause a long coding session, open:"
        Write-Host "  http://127.0.0.1:$GatePort/gate?session=main&prompt=Continue+large+edit%3F"
    }

    "stop" {
        $state = Load-State
        Stop-Pid $state.mcpPid   "MCP HTTP"
        Stop-Pid $state.reactPid "React dev"
        Stop-Pid $state.gatePid  "Gate"
        Write-Host "  (llama-server: use .\models.ps1 stop)"
        Save-State @{ mcpPid = 0; reactPid = 0; gatePid = 0; modelPid = $state.modelPid }
    }

    "status" {
        $state = Load-State
        Write-Host ""
        Write-Host "KUHUL dev stack:"
        Status-Line $state.modelPid  "llama-server"           "(managed by models.ps1)"
        Status-Line $state.mcpPid    "MCP HTTP"               "http://127.0.0.1:$McpPort/mcp"
        Status-Line $state.reactPid  "React dev"              "http://localhost:$ReactPort"
        Status-Line $state.gatePid   "Gate"                   "http://127.0.0.1:$GatePort/gate?session=main"
        Write-Host ""
    }

    "gate" {
        # Block until the user clicks Continue or Stop on the Gate page, then exit 0 or 1.
        # Used by scripts that need a human go/no-go before the next step.
        $state = Load-State
        if (-not (Pid-Running $state.gatePid)) {
            Write-Error "Gate server is not running. Run .\kuhul-dev.ps1 start first."
            exit 2
        }
        $encoded = [Uri]::EscapeDataString($Prompt)
        Write-Host "Waiting for user at: http://127.0.0.1:$GatePort/gate?session=main&prompt=$encoded"
        $decision = "pending"
        while ($decision -eq "pending") {
            Start-Sleep -Milliseconds 1500
            try {
                $r = Invoke-RestMethod "http://127.0.0.1:$GatePort/poll?session=main" -TimeoutSec 2
                $decision = $r.decision
            } catch {}
        }
        Write-Host "Decision: $decision"
        if ($decision -eq "stop") { exit 1 } else { exit 0 }
    }

    default {
        Write-Host "Unknown command: $Command"
        Write-Host "Usage: .\kuhul-dev.ps1 start|stop|status|gate"
        exit 1
    }
}
