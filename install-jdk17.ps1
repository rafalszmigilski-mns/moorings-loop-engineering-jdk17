# Run from the lab folder: powershell -NoProfile -ExecutionPolicy Bypass -File install-jdk17.ps1
$ErrorActionPreference = 'Stop'

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
  throw 'winget is not available. Install App Installer from Microsoft, then run this script again.'
}
if (-not (Test-Path -LiteralPath '.\mvnw.cmd' -PathType Leaf)) {
  throw 'Run this script from the lab folder containing mvnw.cmd.'
}

winget install --id EclipseAdoptium.Temurin.17.JDK --exact --accept-package-agreements --accept-source-agreements
if ($LASTEXITCODE -ne 0) {
  throw 'JDK installation failed. Check the winget output above.'
}

$jdk = Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -Filter 'jdk-17*' |
  Sort-Object Name -Descending | Select-Object -First 1
if (-not $jdk) {
  throw 'JDK 17 was not found in the default Eclipse Adoptium installation directory.'
}

$env:JAVA_HOME = $jdk.FullName
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
& .\mvnw.cmd -version
if ($LASTEXITCODE -ne 0) {
  throw 'Maven could not run with the selected JDK.'
}
[Environment]::SetEnvironmentVariable('JAVA_HOME', $env:JAVA_HOME, 'User')

Write-Host ''
Write-Host "JAVA_HOME saved for your user: $env:JAVA_HOME"
Write-Host 'To use JDK 17 in this terminal, run:'
Write-Host '$env:JAVA_HOME = [Environment]::GetEnvironmentVariable("JAVA_HOME", "User")'
Write-Host '$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"'
Write-Host 'Restart IntelliJ and select JDK 17 as the project SDK.'
