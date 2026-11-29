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

### Karar: yol bulma

PRD NavigationServer3D diyor; depo tamamen kare tabanlı olduğu için `WarehouseGrid` içinde
**AStarGrid2D** kullanılıyor. Sahnesiz çalışır (yol testleri headless), yerleştirmede yalnızca
değişen kareler güncellenir ve çapraz köşe kesmez. Serbest açılı yerleştirme kapsam dışı olduğundan
navmesh'e ihtiyaç yok.

## Çalıştırma ve kontroller

Godot'ta projeyi aç ve F5. Eğik perspektif kamera yalnızca fareyle: sol sürükle kaydır · sağ sürükle
döndür (bırakılan açıda kalır) · tekerlek yakınlaştır. Sol tık: yürü / raftan al · B: inşa modu (T parça, R döndür, nesneye tık: taşı, Esc iptal) ·
Boşluk: duraklat · 1/2/3: 1x/2x/4x.

Görsel kontrol: `godot --path . --script res://tools/screenshot.gd -- <klasör>` sahneyi açıp
ekran görüntüleri kaydeder.

## Görünüm ve arayüz

- **Arayüz** (Claude Design taslağından): açık krem tema `src/ui/ui_style.gd`, kodla çizilen simgeler
  `src/ui/icon.gd`. Üstte kartlı bar (kasa, memnuniyet, saat, hız, açık sipariş, firma alım saatleri),
  solda sipariş paneli, "Depo yönetimi" penceresinde Stok · Otomasyon · İnşa · Depo ve seviye sekmeleri,
  dişli altında kayıt ayarları.
- **3B:** model dosyası yok; düşük poligonlu nesneler `src/game/props.gd`, bina ve çevre
  `src/game/building.gd`. Statik parçalar malzemeye göre tek ağda birleştirilir (`Props.bake`).
  Kameraya bakan duvarlar alçalır.
- **Gün ışığı:** güneş mesai boyunca döner ve renk değiştirir (sabah ılık, akşam turuncu, 20:00'ye doğru
  alacakaranlık); akşamüstü sokak lambaları, depo içi ışıklar ve ofis pencereleri yanar.
- **Çevre:** binanın batısında camlı ofis eki, iki otopark, bisiklet parkı. Rafların önü koridor olarak
  boyanır (sarı şerit, koridor harfi); fare altındaki nesnenin dış çizgisi sarı çizilir.
- **Bant:** masadan rampalara giden yer bandı ızgarada sabit bir nesnedir (x=10, y=1..8; uçları geçit).
  Eski kayıtlara yüklenirken eklenir, üstünde kalan karakterler yakın boş kareye alınır.
- **Tedarik:** adetle sipariş (adetler kolilere bölünür), otomatik tedarik anahtarı (stok + yoldaki
  eşiğin altına inince sipariş). **Siparişler:** K-gün-sıra numarası, teslimde 1-5 yıldız, son gönderilenler.
  Bant firma alanlarına ayırma kollarıyla dağıtır.
- **Paketleme masası:** masaya gelince kamera açısını bozmadan masaya yaklaşır, panel ekranın altında
  açılır. Masada ürünler durur; kutu seçilince açık kutu belirip ürünler içine dizilir, bantlayınca
  kapaklar kapanır, etiket kutunun üstüne yapışır (`src/game/pack_view.gd`). Bitince kamera eski yerine döner.
- **Otomasyon** (`src/core/automation.gd`, çalışan sistemi yerine): sırayla alınan dört adım.
  Bant makinesi (kutu seçilince bantlar) → etiket otomatı (etiketleyip banda koyar) → toplayıcı robot
  (alım saati en yakın siparişi 30 dk'da toplayıp bekleme alanına bırakır, boşken koli dizer) →
  paketleme robotu (bekleme alanındaki sepeti 15 dk'da en küçük kutuya koyup banda verir).
  Süreler `balance` içinde; eski kayıtlardaki çalışanlar yüklenirken kaldırılır.
- Arayüz akışı doğrulaması: `godot --headless --path . --script res://tools/verify_ui.gd`

## Seviye ve kayıt

- **Seviye:** 10 depo seviyesi; XP eşikleri, ürün/firma açılışları, bölgeler (`zones`) ve inşa
  parçası seviyeleri (`piece_levels`) `data/game_data.json` içinde. Mantık: `src/core/progression.gd`.
- **Kayıt biçimi:** `src/core/save_game.gd`. Dosyada `version` (biçim), `game_version` ve
  `saved_at` bulunur. Eski biçimler `migrate()` ile güncellenir, bozuk dosya `validate()` ile
  çökmeden reddedilir. RNG durumu metin olarak, Godot'nun JSON okuyucusunun yuvarladığı
  ondalıklar `f64:<bitler>` olarak saklanır; böylece yüklenen oyun birebir aynı devam eder.
- **Otomatik kayıt:** `user://kargola_save.json` (Web'de tarayıcı deposu) — gün sonunda, yeni
  günde, 2 dakikada bir, pencere odaktan çıkınca. Önceki kayıt `.bak.json` olarak saklanır.
  Dişli (ayarlar) menüsünden dosyaya indirilir ve dosyadan yüklenir.
- **Çevrimdışı:** `src/core/offline.gd`. En fazla 12 saat sayılır; 12 saat bir mesai kadar
  iş eder. Toplayıcı robot varsa koliler dizilir; paketleme robotu da varsa stok yettiği kadar sipariş
  tamamlanır. Saat ilerlemez.
- Sahne üzerinden doğrulama (oyuncunun kaydına dokunmaz):
  `godot --headless --path . --script res://tools/verify_save_flow.gd`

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
