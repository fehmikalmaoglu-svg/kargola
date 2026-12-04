# Kargola Erken Erişim sürümünü üretir:
#   1) testleri çalıştırır, 2) oyunu build\windows\Kargola.exe olarak dışa aktarır,
#   3) Inno Setup ile build\installer\Kargola-<sürüm>-ErkenErisim-Kurulum.exe kurulum dosyasını derler.
# Kullanım (proje klasöründe):  powershell -ExecutionPolicy Bypass -File tools\build_release.ps1
param(
    [string]$Godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe",
    [string]$Iscc = "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
    [switch]$SkipTests
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$version = (Select-String -Path "project.godot" -Pattern '^config/version="(.+)"').Matches[0].Groups[1].Value
Write-Host "Kargola $version (Erken Erişim)"

if (-not $SkipTests) {
    $env:GODOT = $Godot
    & "$PSScriptRoot\run_tests.ps1" -Scene
    if ($LASTEXITCODE -ne 0) { throw "Testler ya da sahne denetimleri başarısız" }
}

New-Item -ItemType Directory -Force "build\windows" | Out-Null
& $Godot --headless --path . --export-release "Windows" "build/windows/Kargola.exe"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path "build\windows\Kargola.exe")) { throw "Dışa aktarma başarısız" }

# Eski çıktıyı sil: antivirüs taradığı dosyanın üstüne yazılırken Inno Setup "EndUpdateResource" hatası verebiliyor.
Remove-Item "build\installer\*.exe" -Force -ErrorAction SilentlyContinue
& $Iscc "/DAppVersion=$version" "installer\kargola.iss"
if ($LASTEXITCODE -ne 0) { throw "Kurulum derlenemedi" }
Get-ChildItem "build\installer\*.exe" | ForEach-Object { Write-Host ("Hazır: {0} ({1:N1} MB)" -f $_.FullName, ($_.Length / 1MB)) }
