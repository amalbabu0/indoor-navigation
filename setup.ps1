# One-time setup for the customer app (run after installing Flutter + Android Studio).
# Usage:  powershell -ExecutionPolicy Bypass -File .\setup.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Host 'Flutter was not found. Install Flutter and Android Studio first, then reopen this terminal.' -ForegroundColor Red
  exit 1
}

$app = Join-Path $root 'customer_app'
$gen = Join-Path $root '_gen'

# 1. Generate the Android project in a temp folder, then copy only android/ in,
#    so our own lib/ and pubspec.yaml are never overwritten.
if (-not (Test-Path (Join-Path $app 'android'))) {
  flutter create --platforms=android --org com.indoornav --project-name customer_app $gen
  Copy-Item (Join-Path $gen 'android') (Join-Path $app 'android') -Recurse
  Remove-Item $gen -Recurse -Force
}

# 2. Add the Bluetooth and location permissions to the Android manifest.
$manifest = Join-Path $app 'android\app\src\main\AndroidManifest.xml'
$xml = Get-Content $manifest -Raw
if ($xml -notmatch 'BLUETOOTH_SCAN') {
  $perms = @'
    <uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>
    <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30"/>
    <uses-permission android:name="android.permission.BLUETOOTH_SCAN"/>
    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-feature android:name="android.hardware.bluetooth_le" android:required="true"/>

'@
  $xml = $xml -replace '(?m)^(\s*)<application', ($perms + '$1<application')
  [IO.File]::WriteAllText($manifest, $xml, (New-Object Text.UTF8Encoding($false)))
}

# 3. Fetch packages and run the logic tests.
Push-Location $app
flutter pub get
Pop-Location

Push-Location (Join-Path $root 'packages\nav_core')
dart pub get
dart test
Pop-Location

Write-Host "`nDone. Plug in your Android phone (USB debugging on), then:  cd customer_app; flutter run" -ForegroundColor Green
