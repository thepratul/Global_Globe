# 🔐 Push to GitHub - Use This Script

# STEP 1: Generate GitHub Token
# Go to: https://github.com/settings/tokens
# Click "Generate new token (classic)"
# Select "repo" scope
# Copy the token

# STEP 2: Run this script with your token
param(
    [Parameter(Mandatory=$true)]
    [string]$Token
)

$git = "C:\Program Files\Git\bin\git.exe"
$projectPath = "C:\Users\91705\Desktop\GG"

Set-Location $projectPath

Write-Host "=== Pushing to GitHub ===" -ForegroundColor Cyan
Write-Host ""

# Update remote URL with token
& $git remote set-url origin "https://PratulM123:$Token@github.com/PratulM123/GG.git"

# Push
Write-Host "Pushing changes..." -ForegroundColor Yellow
& $git push -u origin main

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "✅ Successfully pushed to GitHub!" -ForegroundColor Green
    Write-Host "View at: https://github.com/PratulM123/GG" -ForegroundColor Cyan
    
    # Remove token from remote URL for security
    & $git remote set-url origin "https://github.com/PratulM123/GG.git"
    Write-Host ""
    Write-Host "✅ Token removed from remote URL for security" -ForegroundColor Green
} else {
    Write-Host ""
    Write-Host "❌ Push failed. Check your token and try again." -ForegroundColor Red
}
