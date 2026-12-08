param(
    [string]$Source = "."   # local repo path or remote URL
)

$ErrorActionPreference = 'Stop'
$repoRoot = $PSScriptRoot

Write-Host ""
Write-Host "==================================================="
Write-Host " Kuhul Daemon CI-CL"
Write-Host "==================================================="
Write-Host ""

# ---- Clone into temp ------------------------------------

$tmpDir = Join-Path $env:TEMP "knumatic-ci-$(Get-Date -Format 'yyyyMMddHHmmss')"
Write-Host "[setup] Cloning into $tmpDir ..."
git clone $Source $tmpDir --quiet
Write-Host "[setup] Clone ready"
Write-Host ""

$fail = $false

try {
    Set-Location $tmpDir

    # ---- Job 1: Grammar contract --------------------------

    Write-Host "[grammar-contract] Checking EBNF files..."

    foreach ($f in @(
        "grammar\rule-jsonl.parser.ebnf",
        "grammar\rule-jsonl.compiler.ebnf",
        "grammar\rule-jsonl.generator.ebnf"
    )) {
        if (-not (Test-Path $f)) { throw "Missing: $f" }
    }

    foreach ($t in '@map','@reduce','@accumulate','@filter','@if') {
        if (-not (Select-String -Path "grammar\rule-jsonl.parser.ebnf" -SimpleMatch $t -Quiet)) {
            throw "Parser grammar missing: $t"
        }
    }

    foreach ($t in 'ExcludeInitFromComparison','PreserveOuterArrayLength','FullTraversal') {
        if (-not (Select-String -Path "grammar\rule-jsonl.compiler.ebnf" -SimpleMatch $t -Quiet)) {
            throw "Compiler contract missing: $t"
        }
    }

    Write-Host "[grammar-contract] PASS"
    Write-Host ""

    # ---- Job 2: Semantic intent ---------------------------

    Write-Host "[intent-semantics] Running adapter..."

    if (-not (Test-Path "tools\kuhul-daemon-grammar-ci")) {
        throw "tools\kuhul-daemon-grammar-ci not found"
    }

    $adapterArgs = @(
        "tools/kuhul-daemon-grammar-ci",
        "--parser",            "grammar/rule-jsonl.parser.ebnf",
        "--semantics",         "grammar/rule-jsonl.compiler.ebnf",
        "--generator",         "grammar/rule-jsonl.generator.ebnf",
        "--model-edit-parser", "grammar/kuhul-daemon.model-edit.parser.ebnf",
        "--model-edit-semantics","grammar/kuhul-daemon.model-edit.compiler.ebnf",
        "--key-grammar",       "grammar/key-grammar-json.runtime.v4.ebnf",
        "--fixtures",          ".github/intent-fixtures.jsonl",
        "--trace-report",      "semantic-ci-report.json"
    )
    if (Test-Path ".github\model-edits.jsonl") {
        $adapterArgs += "--model-edits",".github/model-edits.jsonl",
                        "--model-edit-report","model-edit-ci-report.json"
    }

    & node @adapterArgs
    if ($LASTEXITCODE -ne 0) { throw "Adapter exited $LASTEXITCODE" }

    Write-Host "[intent-semantics] PASS"
    Write-Host ""
    Write-Host "==================================================="
    Write-Host " CI-CL PASS"
    Write-Host "==================================================="

} catch {
    Write-Host ""
    Write-Host "FAIL: $_"
    $fail = $true
} finally {
    Set-Location $repoRoot
    Write-Host ""
    Write-Host "[cleanup] Removing $tmpDir ..."
    Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "[cleanup] Done"
}

exit ($fail ? 1 : 0)
