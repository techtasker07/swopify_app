# Dojah Verification Edge Function Deployment Script

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Dojah Verification Function Deployment" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check if Supabase CLI is installed
Write-Host "Checking Supabase CLI installation..." -ForegroundColor Yellow
$supabaseCli = Get-Command supabase -ErrorAction SilentlyContinue

if (-not $supabaseCli) {
    Write-Host "❌ Supabase CLI not found!" -ForegroundColor Red
    Write-Host "Install it with: npm install -g supabase" -ForegroundColor Yellow
    exit 1
}

Write-Host "✅ Supabase CLI found" -ForegroundColor Green
Write-Host ""

# Check if user is logged in
Write-Host "Checking Supabase login status..." -ForegroundColor Yellow
$loginCheck = supabase projects list 2>&1

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Not logged in to Supabase" -ForegroundColor Red
    Write-Host "Please run: supabase login" -ForegroundColor Yellow
    exit 1
}

Write-Host "✅ Logged in to Supabase" -ForegroundColor Green
Write-Host ""

# Deploy the function
Write-Host "Deploying dojah-verify function..." -ForegroundColor Yellow
supabase functions deploy dojah-verify

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "✅ Function deployed successfully!" -ForegroundColor Green
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "Next Steps:" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "1. Test the function with a sample request" -ForegroundColor White
    Write-Host "2. Check the Supabase dashboard for logs" -ForegroundColor White
    Write-Host "3. Update your Flutter app to use the function" -ForegroundColor White
    Write-Host ""
    Write-Host "Dojah Credentials:" -ForegroundColor Yellow
    Write-Host "  API Token: tUjlQBsX3RMiC7va" -ForegroundColor White
    Write-Host "  App ID: 6a0f196f6e604efdf50b403b" -ForegroundColor White
    Write-Host "  Public Key: prod_pk_2ilhG00rHz1dYbbHEontaXSMi" -ForegroundColor White
    Write-Host ""
} else {
    Write-Host ""
    Write-Host "❌ Deployment failed!" -ForegroundColor Red
    Write-Host "Check the error messages above" -ForegroundColor Yellow
    exit 1
}
