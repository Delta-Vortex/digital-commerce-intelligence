# One-time setup: installs the packages, signs in to Google and tests the connection to BigQuery.
# The sign-in is stored in your Windows user profile by Google's own tool, outside this project.
param([Parameter(Mandatory = $true)][string]$Project)

$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

$gcloud = @(
    "$env:LOCALAPPDATA\Google\Cloud SDK\google-cloud-sdk\bin\gcloud.cmd",
    "${env:ProgramFiles(x86)}\Google\Cloud SDK\google-cloud-sdk\bin\gcloud.cmd",
    "$env:ProgramFiles\Google\Cloud SDK\google-cloud-sdk\bin\gcloud.cmd"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $gcloud) {
    $found = Get-Command gcloud.cmd -ErrorAction SilentlyContinue
    if ($found) { $gcloud = $found.Source }
}
if (-not $gcloud) { Write-Host "Google Cloud CLI not found. Finish its installation, then run this again."; exit 1 }

New-Item -ItemType Directory -Force "local" | Out-Null
[System.IO.File]::WriteAllText("$PWD\local\project.txt", $Project)

Write-Host "Installing packages..."
if (-not (Test-Path ".venv")) { python -m venv .venv }
& .\.venv\Scripts\python -m pip install --quiet --disable-pip-version-check -r requirements.txt
if ($LASTEXITCODE -ne 0) { Write-Host "Package installation failed"; exit 1 }

if (-not (Test-Path "$env:APPDATA\gcloud\application_default_credentials.json")) {
    Write-Host "Opening the Google sign-in in your browser..."
    & $gcloud auth application-default login --disable-quota-project
    if ($LASTEXITCODE -ne 0) { Write-Host "Sign-in was not completed"; exit 1 }
}
& $gcloud auth application-default set-quota-project $Project
if ($LASTEXITCODE -ne 0) { Write-Host "Could not select the project $Project"; exit 1 }

& .\.venv\Scripts\python -c "import sys; sys.path.insert(0, 'scripts'); import warehouse; print('Connected:', list(warehouse.connect().query('SELECT 1 AS ok').result())[0].ok == 1)"
if ($LASTEXITCODE -ne 0) { Write-Host "Could not connect to BigQuery"; exit 1 }
Write-Host "SETUP FINISHED"
