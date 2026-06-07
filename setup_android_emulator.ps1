# Android Emulator Setup Script for Flutter
# This script deletes old emulators and creates a fresh, reliable one

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Android Emulator Setup for Flutter" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Set Android SDK path
$ANDROID_SDK = "$env:LOCALAPPDATA\Android\Sdk"
$AVDMANAGER = "$ANDROID_SDK\cmdline-tools\latest\bin\avdmanager.bat"
$SDKMANAGER = "$ANDROID_SDK\cmdline-tools\latest\bin\sdkmanager.bat"

# Check if Android SDK exists
if (-not (Test-Path $ANDROID_SDK)) {
    Write-Host "ERROR: Android SDK not found at $ANDROID_SDK" -ForegroundColor Red
    Write-Host "Please install Android Studio first." -ForegroundColor Yellow
    exit 1
}

Write-Host "Step 1: Listing existing emulators..." -ForegroundColor Yellow
& $AVDMANAGER list avd
Write-Host ""

Write-Host "Step 2: Deleting old emulators..." -ForegroundColor Yellow
$existingAVDs = & $AVDMANAGER list avd | Select-String "Name:" | ForEach-Object { $_.ToString().Replace("Name:", "").Trim() }

foreach ($avd in $existingAVDs) {
    if ($avd) {
        Write-Host "  Deleting: $avd" -ForegroundColor Gray
        & $AVDMANAGER delete avd -n $avd
    }
}
Write-Host "  All old emulators deleted!" -ForegroundColor Green
Write-Host ""

Write-Host "Step 3: Installing required system image..." -ForegroundColor Yellow
Write-Host "  Installing Android 34 (Android 14) with Google Play Store..." -ForegroundColor Gray
& $SDKMANAGER "system-images;android-34;google_apis_playstore;x86_64" --channel=0
Write-Host "  System image installed!" -ForegroundColor Green
Write-Host ""

Write-Host "Step 4: Creating new emulator..." -ForegroundColor Yellow
$emulatorName = "flutter_android_emulator"
$deviceType = "pixel_6"
$systemImage = "system-images;android-34;google_apis_playstore;x86_64"

Write-Host "  Name: $emulatorName" -ForegroundColor Gray
Write-Host "  Device: Pixel 6" -ForegroundColor Gray
Write-Host "  Android Version: 14 (API 34)" -ForegroundColor Gray
Write-Host "  System Image: Google Play Store x86_64" -ForegroundColor Gray
Write-Host ""

# Create the AVD with optimal settings
& $AVDMANAGER create avd `
    --name $emulatorName `
    --package $systemImage `
    --device $deviceType `
    --force

Write-Host "  Emulator created successfully!" -ForegroundColor Green
Write-Host ""

Write-Host "Step 5: Configuring emulator settings..." -ForegroundColor Yellow
$avdPath = "$env:USERPROFILE\.android\avd\$emulatorName.avd"
$configFile = "$avdPath\config.ini"

if (Test-Path $configFile) {
    # Read existing config
    $config = Get-Content $configFile
    
    # Update or add settings for better performance
    $newConfig = @()
    $settingsToUpdate = @{
        'hw.ramSize' = '4096'
        'hw.gpu.enabled' = 'yes'
        'hw.gpu.mode' = 'auto'
        'hw.keyboard' = 'yes'
        'hw.mainKeys' = 'yes'
        'hw.sdCard' = 'yes'
        'sdcard.size' = '1024M'
        'disk.dataPartition.size' = '6G'
        'fastboot.chosenSnapshotFile' = ''
        'fastboot.forceChosenSnapshotBoot' = 'no'
        'fastboot.forceColdBoot' = 'no'
        'fastboot.forceFastBoot' = 'yes'
        'hw.audioInput' = 'yes'
        'hw.audioOutput' = 'yes'
        'hw.camera.back' = 'emulated'
        'hw.camera.front' = 'emulated'
        'hw.gps' = 'yes'
        'hw.sensors.orientation' = 'yes'
        'hw.sensors.proximity' = 'yes'
    }
    
    $updatedKeys = @()
    foreach ($line in $config) {
        $updated = $false
        foreach ($key in $settingsToUpdate.Keys) {
            if ($line -match "^$key\s*=") {
                $newConfig += "$key=$($settingsToUpdate[$key])"
                $updatedKeys += $key
                $updated = $true
                break
            }
        }
        if (-not $updated) {
            $newConfig += $line
        }
    }
    
    # Add any settings that weren't in the original config
    foreach ($key in $settingsToUpdate.Keys) {
        if ($updatedKeys -notcontains $key) {
            $newConfig += "$key=$($settingsToUpdate[$key])"
        }
    }
    
    # Write updated config
    $newConfig | Set-Content $configFile
    Write-Host "  Emulator configured for optimal performance!" -ForegroundColor Green
} else {
    Write-Host "  Warning: Config file not found, using defaults" -ForegroundColor Yellow
}
Write-Host ""

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Setup Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Emulator Name: $emulatorName" -ForegroundColor White
Write-Host ""
Write-Host "To launch the emulator, run:" -ForegroundColor Yellow
Write-Host "  flutter emulators --launch $emulatorName" -ForegroundColor White
Write-Host ""
Write-Host "Or use:" -ForegroundColor Yellow
Write-Host "  flutter run" -ForegroundColor White
Write-Host ""
Write-Host "To list all devices:" -ForegroundColor Yellow
Write-Host "  flutter devices" -ForegroundColor White
Write-Host ""
