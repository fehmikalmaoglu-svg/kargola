# Kargola testlerini headless çalıştırır. Godot yolu $env:GODOT ile değiştirilebilir.
# -Scene: gerçek sahne denetimlerini (verify_ui, verify_save_flow, verify_truck_load) de çalıştırır.
# Çıktıda "SCRIPT ERROR" görülürse Godot 0 ile çıksa bile sonuç başarısızdır.
param([switch]$Scene)
$ErrorActionPreference = "Continue"
$godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
$root = Split-Path -Parent $PSScriptRoot
& $godot --headless --path $root --import 2>&1 | Out-Null

$scripts = @("res://tests/test_runner.gd")
if ($Scene) {
    $scripts += "res://tools/verify_ui.gd", "res://tools/verify_save_flow.gd", "res://tools/verify_truck_load.gd"
}
$failed = 0
foreach ($s in $scripts) {
    $lines = @(& $godot --headless --path $root --script $s 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $errors = @($lines | Where-Object { $_ -match "SCRIPT ERROR" }).Count
    if ($s -eq "res://tests/test_runner.gd") {
        $lines | Write-Output
    } else {
        $lines | Where-Object { $_ -match "SCRIPT ERROR|FAIL|ERROR" } | Write-Output
        Write-Output "$s : $errors SCRIPT ERROR"
    }
    if ($code -ne 0 -or $errors -gt 0) {
        $failed += 1
        Write-Output "BAŞARISIZ: $s (çıkış $code, $errors SCRIPT ERROR)"
    }
}
exit [int]($failed -gt 0)
