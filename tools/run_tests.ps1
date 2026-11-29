# Kargola testlerini headless çalıştırır. Godot yolu $env:GODOT ile değiştirilebilir.
$godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
$root = Split-Path -Parent $PSScriptRoot
& $godot --headless --path $root --import | Out-Null
& $godot --headless --path $root --script res://tests/test_runner.gd
exit $LASTEXITCODE
