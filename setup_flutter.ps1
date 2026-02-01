# Flutter Setup Script for Windows
# This script helps set up Flutter for the Twoglobes app

Write-Host "=== Flutter Setup for Twoglobes App ===" -ForegroundColor Cyan
Write-Host ""

# Check if Flutter is already installed
$flutterPath = Get-Command flutter -ErrorAction SilentlyContinue
if ($flutterPath) {
    Write-Host "Flutter is already installed!" -ForegroundColor Green
    flutter --version
    exit 0
}

Write-Host "Flutter is not installed. Setting up..." -ForegroundColor Yellow
Write-Host ""

# Create flutter directory in user profile
$flutterDir = "$env:USERPROFILE\flutter"
$flutterZip = "$env:USERPROFILE\flutter.zip"

# Check if Flutter zip exists
if (-not (Test-Path $flutterZip)) {
    Write-Host "Downloading Flutter SDK (this may take a few minutes)..." -ForegroundColor Yellow
    $ProgressPreference = 'SilentlyContinue'
    try {
        Invoke-WebRequest -Uri "https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.24.5-stable.zip" -OutFile $flutterZip
        Write-Host "Download complete!" -ForegroundColor Green
    } catch {
        Write-Host "Download failed. Please download manually from:" -ForegroundColor Red
        Write-Host "https://docs.flutter.dev/get-started/install/windows" -ForegroundColor Yellow
        exit 1
    }
}

# Extract Flutter
if (Test-Path $flutterDir) {
    Write-Host "Flutter directory already exists. Removing old installation..." -ForegroundColor Yellow
    Remove-Item $flutterDir -Recurse -Force
}

Write-Host "Extracting Flutter SDK..." -ForegroundColor Yellow
try {
    Expand-Archive -Path $flutterZip -DestinationPath $env:USERPROFILE -Force
    Write-Host "Extraction complete!" -ForegroundColor Green
} catch {
    Write-Host "Extraction failed: $_" -ForegroundColor Red
    exit 1
}

# Add to PATH for current session
$env:Path += ";$flutterDir\bin"

# Verify installation
Write-Host ""
Write-Host "Verifying Flutter installation..." -ForegroundColor Yellow
flutter --version

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "Flutter installed successfully!" -ForegroundColor Green
    Write-Host ""
    Write-Host "IMPORTANT: To make Flutter available permanently, add this to your PATH:" -ForegroundColor Yellow
    Write-Host "$flutterDir\bin" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "You can do this by:" -ForegroundColor Yellow
    Write-Host "1. Opening System Properties > Environment Variables" -ForegroundColor White
    Write-Host "2. Adding $flutterDir\bin to your User PATH variable" -ForegroundColor White
    Write-Host ""
} else {
    Write-Host "Flutter installation verification failed." -ForegroundColor Red
    exit 1
}
