# Run from the lab folder: powershell -NoProfile -ExecutionPolicy Bypass -File setup-windows.ps1
param([string]$LabPath = (Get-Location).Path)

$ErrorActionPreference = 'Stop'
$lab = (Resolve-Path -LiteralPath $LabPath).Path
$required = @(
  'mvnw.cmd', 'scripts/warm-up.ps1', 'hook-lab/probes.ps1',
  'hook-lab/reference/policy.ps1', 'hook-lab/lab.powershell.json',
  '.github/hooks/lab.json', 'tickets/M-103.md'
)
foreach ($file in $required) {
  if (-not (Test-Path -LiteralPath (Join-Path $lab $file) -PathType Leaf)) {
    throw "Not a complete lab folder: missing $file in $lab"
  }
}

if (-not (Get-Command java -ErrorAction SilentlyContinue) -or
    -not (Get-Command javac -ErrorAction SilentlyContinue)) {
  throw 'JDK 17 must be on PATH. Install it or update PATH, then run this script again.'
}
$javaVersion = cmd /c 'java -version 2>&1'
if ($LASTEXITCODE -ne 0 -or ($javaVersion -join "`n") -notmatch 'version "(\d+)' -or
    [int]$Matches[1] -lt 17) {
  throw "JDK 17 or later must be first on PATH. Found: $($javaVersion -join ' ')"
}

Write-Host "This switches $lab to the PowerShell hooks."
Write-Host 'It replaces .github/hooks/lab.json and updates the generator commands in tickets/M-103.md.'
Write-Host 'The warm-up downloads Maven dependencies and removes .loop and target/pit-reports.'
if ((Read-Host 'Continue? [y/N]') -notmatch '^(y|yes)$') {
  Write-Host 'Setup cancelled; no files changed.'
  exit 1
}

Push-Location $lab
try {
  Write-Host 'Checking the PowerShell reference policy...'
  & powershell -NoProfile -ExecutionPolicy Bypass -File hook-lab/probes.ps1 hook-lab/reference/policy.ps1
  if ($LASTEXITCODE -ne 0) { throw 'Reference policy probes failed.' }

  Write-Host 'Warming up Maven and checking the generator...'
  & powershell -NoProfile -ExecutionPolicy Bypass -File scripts/warm-up.ps1
  if ($LASTEXITCODE -ne 0) { throw 'Warm-up failed. See target/warm-up.log.' }

  $ticketPath = Join-Path $lab 'tickets/M-103.md'
  $ticket = [System.IO.File]::ReadAllText($ticketPath)
  $ticket = $ticket.Replace(
    'node scripts/generate-rates.mjs --check',
    'powershell -NoProfile -ExecutionPolicy Bypass -File scripts/generate-rates.ps1 -Check'
  ).Replace(
    'node scripts/generate-rates.mjs',
    'powershell -NoProfile -ExecutionPolicy Bypass -File scripts/generate-rates.ps1'
  )
  [System.IO.File]::WriteAllText($ticketPath, $ticket, (New-Object System.Text.UTF8Encoding $false))
  Copy-Item -LiteralPath 'hook-lab/lab.powershell.json' -Destination '.github/hooks/lab.json' -Force

  Write-Host ''
  Write-Host 'PowerShell fallback ready. Hooks remain switched off for the exercise.'
  Write-Host 'Use hook-lab/policy.ps1 for the exercise and approve shell(powershell).'
  Write-Host 'Sign in to Copilot, set IntelliJ project SDK to JDK 17, and start Copilot in the lab folder.'
  Write-Host 'The starter policy probes are expected to fail until the exercise is completed.'
  Write-Host 'Copilot invoking these hooks on Windows has not yet been verified.'
} finally {
  Pop-Location
}
