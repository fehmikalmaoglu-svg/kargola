# Kargola

İzometrik 3D depo ve kargo yönetim simülasyonu. Godot 4.7 + GDScript, Compatibility (WebGL 2), tek iş parçacıklı Web dışa aktarımı.

## Yapı

```
src/core/   Sahneden bağımsız oyun mantığı (test edilen kısım)
src/game/   Sahneler: ızgara, navigasyon, karakterler, kamera
src/ui/     Arayüz (Control düğümleri)
data/       Oyun verisi (ürünler, kutular, firmalar, denge) — şimdilik yer tutucu
tests/      Headless testler (test_*.gd, TestCase'ten türer)
tools/      Yardımcı betikler
```

Kural: oyun mantığı `src/core` içinde, sahneye dokunmadan yazılır. Sahneler yalnızca bu sınıfları çağırır ve gösterir.

## Testler

```powershell
$env:GODOT = "C:\yol\Godot_v4.7.2-stable_win64_console.exe"
./tools/run_tests.ps1
```

Yeni test: `tests/test_<konu>.gd` oluştur, `extends TestCase`, metotlar `func test_x() -> bool:` ve son satır `return true`.

## Web dışa aktarımı

Godot'ta *Editor → Manage Export Templates* ile 4.7.2 şablonlarını kur, sonra:

```powershell
godot --headless --path . --export-release "Web" build/web/index.html
```
