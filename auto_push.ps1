# Auto-push script - Run this AFTER Git installation completes
# Save as: auto_push.ps1

Write-Host "=== Auto Push to GitHub ===" -ForegroundColor Cyan
Write-Host ""

# Find Git
$gitPaths = @(
    "C:\Program Files\Git\bin\git.exe",
    "C:\Program Files (x86)\Git\bin\git.exe",
    "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Git.Git_Microsoft.Winget.Source_8wekyb3d8bbwe\Git\bin\git.exe"
)

$git = $null
foreach ($path in $gitPaths) {
    if (Test-Path $path) {
        $git = $path
        Write-Host "Found Git at: $path" -ForegroundColor Green
        break
    }
}

if (-not $git) {
    Write-Host "ERROR: Git not found!" -ForegroundColor Red
    Write-Host "Please install Git from: https://git-scm.com/download/win" -ForegroundColor Yellow
    Write-Host "Then restart PowerShell and run this script again." -ForegroundColor Yellow
    exit 1
}

# Navigate to project
$projectPath = "C:\Users\91705\Desktop\GG"
Set-Location $projectPath
Write-Host "Changed to: $projectPath" -ForegroundColor Green
Write-Host ""

# Configure Git
Write-Host "Configuring Git..." -ForegroundColor Cyan
& $git config --global user.name "Pratul Mishra"
& $git config --global user.email "pratulmishr@gmail.com"
Write-Host "Git configured!" -ForegroundColor Green
Write-Host ""

# Check status
Write-Host "Checking git status..." -ForegroundColor Cyan
& $git status
Write-Host ""

# Add code files
Write-Host "Adding code files..." -ForegroundColor Cyan
& $git add lib/services/auth_service.dart
& $git add lib/screens/login_screen.dart
& $git add pubspec.yaml
Write-Host "Files added!" -ForegroundColor Green
Write-Host ""

# Commit
Write-Host "Committing changes..." -ForegroundColor Cyan
& $git commit -m "Fix authentication: Improve signup error messages and email/password login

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
Write-Host "Note: You may be asked for GitHub credentials" -ForegroundColor Yellow
Write-Host ""

& $git push origin main

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "✅ Successfully pushed to GitHub!" -ForegroundColor Green
    Write-Host "View at: https://github.com/PratulM123/GG" -ForegroundColor Cyan
} else {
    Write-Host ""
    Write-Host "ERROR: Push failed!" -ForegroundColor Red
    Write-Host ""
    Write-Host "If authentication failed:" -ForegroundColor Yellow
    Write-Host "1. Go to: https://github.com/settings/tokens" -ForegroundColor White
    Write-Host "2. Generate new token (classic) with 'repo' scope" -ForegroundColor White
    Write-Host "3. Use token as password when pushing" -ForegroundColor White
    Write-Host ""
    Write-Host "Or run manually:" -ForegroundColor Yellow
    Write-Host "& '$git' push origin main" -ForegroundColor White
}
