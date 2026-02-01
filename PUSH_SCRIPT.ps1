# Git Push Script for Twoglobes App
# Run this AFTER installing Git

Write-Host "=== Git Push Script ===" -ForegroundColor Cyan
Write-Host ""

# Check if Git is installed
try {
    $gitVersion = git --version
    Write-Host "Git found: $gitVersion" -ForegroundColor Green
} catch {
    Write-Host "ERROR: Git is not installed!" -ForegroundColor Red
    Write-Host "Please install Git from: https://git-scm.com/download/win" -ForegroundColor Yellow
    Write-Host "Then restart PowerShell and run this script again." -ForegroundColor Yellow
    exit 1
}

# Navigate to project
$projectPath = "C:\Users\91705\Desktop\GG"
if (-not (Test-Path $projectPath)) {
    Write-Host "ERROR: Project folder not found at $projectPath" -ForegroundColor Red
    exit 1
}

Set-Location $projectPath
Write-Host "Changed to: $projectPath" -ForegroundColor Green
Write-Host ""

# Configure Git (if not already configured)
Write-Host "Configuring Git..." -ForegroundColor Cyan
git config --global user.name "Pratul Mishra"
git config --global user.email "pratulmishr@gmail.com"
Write-Host "Git configured!" -ForegroundColor Green
Write-Host ""

# Check status
Write-Host "Checking git status..." -ForegroundColor Cyan
git status
Write-Host ""

# Add only code files (exclude .md files)
Write-Host "Adding code files..." -ForegroundColor Cyan
git add lib/services/auth_service.dart
git add lib/screens/login_screen.dart
git add pubspec.yaml

# Check what will be committed
Write-Host ""
Write-Host "Files staged for commit:" -ForegroundColor Cyan
git status --short
Write-Host ""

# Ask for confirmation
$confirm = Read-Host "Do you want to commit and push these changes? (y/n)"
if ($confirm -ne "y" -and $confirm -ne "Y") {
    Write-Host "Cancelled." -ForegroundColor Yellow
    exit 0
}

# Commit
Write-Host ""
Write-Host "Committing changes..." -ForegroundColor Cyan
git commit -m "Fix authentication: Improve signup error messages and email/password login

- Enhanced signup error handling to show specific Auth0 error reasons
- Fixed login screen to use email/password authentication  
- Added platform-aware redirect URI support
- Improved user-friendly error messages"

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Commit failed!" -ForegroundColor Red
    exit 1
}

Write-Host "Committed successfully!" -ForegroundColor Green
Write-Host ""

# Push
Write-Host "Pushing to GitHub..." -ForegroundColor Cyan
Write-Host "Note: You may be asked for your GitHub username and password/token" -ForegroundColor Yellow
Write-Host ""

git push origin main

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "✅ Successfully pushed to GitHub!" -ForegroundColor Green
    Write-Host "View at: https://github.com/PratulM123/GG" -ForegroundColor Cyan
} else {
    Write-Host ""
    Write-Host "ERROR: Push failed!" -ForegroundColor Red
    Write-Host "If authentication failed, use a Personal Access Token:" -ForegroundColor Yellow
    Write-Host "1. Go to: https://github.com/settings/tokens" -ForegroundColor White
    Write-Host "2. Generate new token (classic) with 'repo' scope" -ForegroundColor White
    Write-Host "3. Use token as password when pushing" -ForegroundColor White
}
