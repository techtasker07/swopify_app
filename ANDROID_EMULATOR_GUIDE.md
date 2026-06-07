# Android Emulator Setup Guide

## ✅ Emulator Successfully Created!

Your fresh Android emulator is ready to use.

### Emulator Details

- **Name**: `flutter_android_emulator`
- **Device**: Pixel 6
- **Android Version**: Android 15 (API 35)
- **System Image**: Google Play Store x86_64
- **RAM**: 4096 MB (4 GB)
- **Storage**: 6 GB
- **GPU**: Enabled (Hardware Acceleration)

## How to Use

### 1. Launch the Emulator

**Option A: Using Flutter Command**
```bash
flutter emulators --launch flutter_android_emulator
```

**Option B: Using Android Studio**
1. Open Android Studio
2. Click "Device Manager" (phone icon in toolbar)
3. Find "flutter_android_emulator"
4. Click the play button ▶️

**Option C: Using Command Line**
```bash
emulator -avd flutter_android_emulator
```

### 2. Wait for Emulator to Boot

The emulator takes 30-60 seconds to fully boot the first time. You'll know it's ready when:
- The Android home screen appears
- The status bar shows signal and battery icons
- You can interact with the screen

### 3. Run Your Flutter App

Once the emulator is running:

```bash
# Check if emulator is detected
flutter devices

# Run your app
flutter run
```

Flutter will automatically detect the emulator and deploy your app.

## Quick Commands

### List All Emulators
```bash
flutter emulators
```

### List Connected Devices
```bash
flutter devices
```

### Run on Specific Device
```bash
flutter run -d emulator-5554
```
(The device ID will be shown in `flutter devices`)

### Stop Running Process
Press `q` in the terminal where Flutter is running, or:
```bash
# Find and kill the process
taskkill /F /IM flutter.exe
```

## Troubleshooting

### Emulator Won't Start

**Issue**: Emulator fails to launch

**Solutions**:
1. **Enable Virtualization in BIOS**
   - Restart computer
   - Enter BIOS (usually F2, F10, or Del key)
   - Enable Intel VT-x or AMD-V
   - Save and restart

2. **Check Hyper-V (Windows)**
   ```powershell
   # Disable Hyper-V if needed
   bcdedit /set hypervisorlaunchtype off
   # Restart computer
   ```

3. **Update Graphics Drivers**
   - Update your GPU drivers
   - Restart computer

### Emulator is Slow

**Solutions**:
1. **Increase RAM** (if you have more available):
   ```bash
   # Edit config file
   notepad %USERPROFILE%\.android\avd\flutter_android_emulator.avd\config.ini
   
   # Change: hw.ramSize=4096 to hw.ramSize=8192
   ```

2. **Enable Hardware Acceleration**:
   - Already enabled in your emulator
   - Make sure GPU drivers are updated

3. **Close Other Applications**:
   - Free up system resources
   - Close unnecessary programs

### "No Devices Found" Error

**Issue**: Flutter doesn't detect the emulator

**Solutions**:
1. **Wait Longer**: Emulator may still be booting
2. **Check ADB**:
   ```bash
   adb devices
   ```
   Should show your emulator

3. **Restart ADB**:
   ```bash
   adb kill-server
   adb start-server
   flutter devices
   ```

### App Won't Install

**Issue**: App fails to install on emulator

**Solutions**:
1. **Clean and Rebuild**:
   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

2. **Check Storage**: Emulator has 6GB, should be enough
3. **Restart Emulator**: Close and relaunch

### Emulator Crashes

**Solutions**:
1. **Increase RAM** (see above)
2. **Wipe Data**:
   ```bash
   emulator -avd flutter_android_emulator -wipe-data
   ```
3. **Recreate Emulator**: Run `setup_android_emulator.ps1` again

## Performance Tips

### 1. Use Cold Boot Sparingly
- Keep emulator running during development
- Don't close it between test runs
- Saves boot time

### 2. Enable Instant Run
- Flutter hot reload is already fast
- Keep terminal open for quick reloads

### 3. Optimize Your Code
- Use `const` constructors
- Avoid unnecessary rebuilds
- Profile with Flutter DevTools

### 4. Use Physical Device
- For best performance, use a real Android phone
- Connect via USB
- Enable USB debugging

## Connecting a Physical Device

### 1. Enable Developer Options
1. Go to Settings → About Phone
2. Tap "Build Number" 7 times
3. Go back to Settings → Developer Options
4. Enable "USB Debugging"

### 2. Connect Device
1. Connect phone via USB
2. Allow USB debugging on phone
3. Run: `flutter devices`
4. Your phone should appear

### 3. Run App
```bash
flutter run
```
Flutter will ask which device to use if multiple are connected.

## Emulator Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| Ctrl + M | Open menu |
| Ctrl + H | Home button |
| Ctrl + B | Back button |
| Ctrl + O | Overview (recent apps) |
| Ctrl + P | Power button |
| Ctrl + K | Show keyboard |
| Ctrl + Up/Down | Volume up/down |
| Ctrl + Left/Right | Rotate screen |

## Advanced Configuration

### Edit Emulator Settings

Config file location:
```
%USERPROFILE%\.android\avd\flutter_android_emulator.avd\config.ini
```

### Useful Settings:
```ini
# RAM (in MB)
hw.ramSize=4096

# Storage (in MB or GB)
disk.dataPartition.size=6G

# GPU
hw.gpu.enabled=yes
hw.gpu.mode=auto

# Camera
hw.camera.back=emulated
hw.camera.front=emulated

# Sensors
hw.gps=yes
hw.sensors.orientation=yes
```

### Create Additional Emulators

```bash
# List available system images
sdkmanager --list | findstr "system-images"

# Create new emulator
avdmanager create avd --name my_emulator --package "system-images;android-34;google_apis_playstore;x86_64" --device "pixel_5"
```

## Maintenance

### Delete Emulator
```bash
avdmanager delete avd -n flutter_android_emulator
```

### List All Emulators
```bash
avdmanager list avd
```

### Update System Images
```bash
sdkmanager --update
```

## Testing Your Setup

### 1. Launch Emulator
```bash
flutter emulators --launch flutter_android_emulator
```

### 2. Wait for Boot (30-60 seconds)

### 3. Check Detection
```bash
flutter devices
```

Should show:
```
sdk gphone64 x86 64 (mobile) • emulator-5554 • android-x64 • Android 15 (API 35)
```

### 4. Run Your App
```bash
cd C:\TECHTASKERSOLUTIONS\swopify\swop2
flutter run
```

### 5. Test Hot Reload
- Make a small change in your code
- Press `r` in the terminal
- Changes should appear instantly

## Success Checklist

✅ Emulator created successfully
✅ Emulator configured for performance
✅ Can launch emulator
✅ Flutter detects emulator
✅ App installs and runs
✅ Hot reload works
✅ No crashes or errors

## Need Help?

### Check Flutter Doctor
```bash
flutter doctor -v
```

### Check Android Licenses
```bash
flutter doctor --android-licenses
```
(Press `y` to accept all licenses)

### Get Emulator Logs
```bash
adb logcat
```

### Flutter Logs
```bash
flutter logs
```

## Quick Reference Card

```bash
# Launch emulator
flutter emulators --launch flutter_android_emulator

# Check devices
flutter devices

# Run app
flutter run

# Hot reload
Press 'r' in terminal

# Hot restart
Press 'R' in terminal

# Quit
Press 'q' in terminal

# Clean build
flutter clean && flutter pub get && flutter run
```

## Next Steps

1. ✅ Emulator is ready
2. Launch emulator: `flutter emulators --launch flutter_android_emulator`
3. Wait for boot (30-60 seconds)
4. Run your app: `flutter run`
5. Start developing!

---

**Note**: Keep the emulator running during development for faster testing. Close it only when you're done for the day.
