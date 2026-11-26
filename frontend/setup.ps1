# FoodExpress - one-time Flutter setup (Windows PowerShell)
# Generates the android/ios/web/windows platform folders and allows the
# Android emulator to call the local HTTP API.

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "Generating platform folders..." -ForegroundColor Cyan
flutter create --project-name foodexpress --org com.foodexpress --platforms=android,ios,web,windows .

$manifest = "android/app/src/main/AndroidManifest.xml"
if (Test-Path $manifest) {
    $xml = Get-Content $manifest -Raw
    if ($xml -notmatch "android.permission.INTERNET") {
        $xml = $xml -replace "<application", "<uses-permission android:name=`"android.permission.INTERNET`"/>`r`n    <application"
    }
    if ($xml -notmatch "usesCleartextTraffic") {
        $xml = $xml -replace "<application", "<application android:usesCleartextTraffic=`"true`""
    }
    Set-Content $manifest $xml
    Write-Host "Patched AndroidManifest.xml (INTERNET + cleartext HTTP)" -ForegroundColor Green
}

flutter pub get
Write-Host "`nDone! Start the backend first, then run:  flutter run -d chrome" -ForegroundColor Green
