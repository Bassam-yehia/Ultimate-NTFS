param(
    [switch]$BuildApk = $false
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot
try {
    Write-Host "=== Running flutter pub get ==="
    flutter pub get

    Write-Host "=== Running flutter analyze ==="
    flutter analyze

    Write-Host "=== Running flutter test ==="
    flutter test

    if ($BuildApk) {
        Write-Host "=== Building debug APK ==="
        flutter build apk --debug
    }
} finally {
    Pop-Location
}
