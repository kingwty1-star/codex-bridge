param(
    [string]$Prompt,
    [string]$PromptFile,
    [string]$WorkDir = (Get-Location).Path,
    [ValidateSet("read-only", "workspace-write", "danger-full-access")]
    [string]$Sandbox = "read-only",
    [switch]$Persist,
    [string]$Resume,
    [string]$Model,
    [ValidateSet("", "low", "medium", "high", "xhigh")]
    [string]$ReasoningEffort = "",
    [switch]$Json,
    [string]$OutputLastMessage,
    [switch]$CheckOnly
)

$ErrorActionPreference = "Stop"
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = $utf8NoBom
[Console]::InputEncoding = $utf8NoBom
[Console]::OutputEncoding = $utf8NoBom

function Resolve-CodexBinary {
    $cmd = Get-Command codex -ErrorAction SilentlyContinue
    if ($cmd -and (Test-Path -LiteralPath $cmd.Source)) {
        return $cmd.Source
    }

    $extRoot = Join-Path $env:USERPROFILE ".vscode\extensions"
    if (Test-Path -LiteralPath $extRoot) {
        $candidates = Get-ChildItem -LiteralPath $extRoot -Directory -Filter "openai.chatgpt-*" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending
        foreach ($dir in $candidates) {
            $bin = Join-Path $dir.FullName "bin\windows-x86_64\codex.exe"
            if (Test-Path -LiteralPath $bin) {
                return $bin
            }
        }
    }

    throw "Unable to locate codex.exe on PATH or under $extRoot\openai.chatgpt-*\bin\windows-x86_64\codex.exe"
}

$codexExe = Resolve-CodexBinary

if ($CheckOnly) {
    Write-Output "CODEX_EXE=$codexExe"
    & $codexExe --version
    & $codexExe login status
    exit $LASTEXITCODE
}

if ($PromptFile) {
    if (-not (Test-Path -LiteralPath $PromptFile)) {
        throw "PromptFile not found: $PromptFile"
    }
    $Prompt = Get-Content -LiteralPath $PromptFile -Raw -Encoding UTF8
}

if ([string]::IsNullOrWhiteSpace($Prompt)) {
    throw "Provide -Prompt or -PromptFile (or pass -CheckOnly)."
}

if (-not (Test-Path -LiteralPath $WorkDir)) {
    throw "WorkDir does not exist: $WorkDir"
}

$argsList = [System.Collections.Generic.List[string]]::new()
$argsList.Add("exec")

if ($Resume) {
    $argsList.Add("resume")
    $argsList.Add("--skip-git-repo-check")
    if ($Model) {
        $argsList.Add("-m")
        $argsList.Add($Model)
    }
    if ($ReasoningEffort) {
        $argsList.Add("-c")
        $argsList.Add("model_reasoning_effort=`"$ReasoningEffort`"")
    }
    if ($Json) {
        $argsList.Add("--json")
    }
    if ($OutputLastMessage) {
        $argsList.Add("-o")
        $argsList.Add($OutputLastMessage)
    }
    if ($Resume -eq "last" -or $Resume -eq "--last") {
        $argsList.Add("--last")
    } else {
        $argsList.Add("--all")
        $argsList.Add($Resume)
    }
    $argsList.Add("-")
} else {
    $argsList.Add("--skip-git-repo-check")
    $argsList.Add("--sandbox")
    $argsList.Add($Sandbox)
    $argsList.Add("-C")
    $argsList.Add($WorkDir)
    if (-not $Persist) {
        $argsList.Add("--ephemeral")
    }
    if ($Model) {
        $argsList.Add("-m")
        $argsList.Add($Model)
    }
    if ($ReasoningEffort) {
        $argsList.Add("-c")
        $argsList.Add("model_reasoning_effort=`"$ReasoningEffort`"")
    }
    if ($Json) {
        $argsList.Add("--json")
    }
    if ($OutputLastMessage) {
        $argsList.Add("-o")
        $argsList.Add($OutputLastMessage)
    }
    $argsList.Add("-")
}

Push-Location -LiteralPath $WorkDir
try {
    $Prompt | & $codexExe @argsList
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
