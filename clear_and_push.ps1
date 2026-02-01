# Clear Git Credentials and Push Script
# Run this in a FRESH PowerShell window

Write-Host "=== Clearing Git Credentials and Pushing ===" -ForegroundColor Cyan
Write-Host ""

cd C:\Users\91705\Desktop\GG
$git = "C:\Program Files\Git\bin\git.exe"
$token = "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"

# Step 1: Clear ALL credential configurations
Write-Host "Step 1: Clearing credential configurations..." -ForegroundColor Yellow
& $git config --global --unset-all credential.helper
& $git config --global --unset-all credential.https://github.com.helper
& $git config --global --unset-all credential.https://github.com.username
& $git config --local --unset-all credential.helper
& $git config --local --unset-all credential.https://github.com.helper

# Step 2: Delete credential files
Write-Host "Step 2: Deleting credential files..." -ForegroundColor Yellow
Remove-Item "$env:USERPROFILE\.git-credentials" -ErrorAction SilentlyContinue
Remove-Item ".git-credentials" -ErrorAction SilentlyContinue

# Step 3: Clear Windows Credential Manager
Write-Host "Step 3: Clearing Windows Credential Manager..." -ForegroundColor Yellow
cmdkey /list | ForEach-Object {
    if ($_ -match "git|github") {
        $target = ($_ -split "Target:")[1].Trim()
        if ($target) {
            cmdkey /delete:$target 2>&1 | Out-Null
        }
    }
}

# Step 4: Set credential helper to store
Write-Host "Step 4: Setting credential helper..." -ForegroundColor Yellow
& $git config --global credential.helper store

# Step 5: Create credentials file
Write-Host "Step 5: Creating credentials file..." -ForegroundColor Yellow
"https://PratulM123:$token@github.com" | Out-File -FilePath "$env:USERPROFILE\.git-credentials" -Encoding ASCII -NoNewline

# Step 6: Set remote URL
Write-Host "Step 6: Setting remote URL..." -ForegroundColor Yellow
& $git remote set-url origin "https://github.com/PratulM123/GG.git"

# Step 7: Push
Write-Host ""
Write-Host "Step 7: Pushing to GitHub..." -ForegroundColor Green
& $git push -u origin main

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "✅ SUCCESS! Pushed to GitHub!" -ForegroundColor Green
    Write-Host "View at: https://github.com/PratulM123/GG" -ForegroundColor Cyan
    
    # Clean up - remove token from remote URL
    & $git remote set-url origin "https://github.com/PratulM123/GG.git"
    Write-Host ""
    Write-Host "✅ Token removed from remote URL for security" -ForegroundColor Green
} else {
    Write-Host ""
    Write-Host "❌ Push failed. Try GitHub Desktop instead:" -ForegroundColor Red
    Write-Host "1. Install: https://desktop.github.com" -ForegroundColor Yellow
    Write-Host "2. Sign in with pratulmishr@gmail.com" -ForegroundColor Yellow
    Write-Host "3. Add repository: C:\Users\91705\Desktop\GG" -ForegroundColor Yellow
    Write-Host "4. Push from GUI" -ForegroundColor Yellow
}
