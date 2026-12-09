# Kargola

İzometrik 3D depo ve kargo yönetim simülasyonu. Godot 4.7 + GDScript, Forward+ (masaüstü; gök ortam ışığı, SSAO, SSIL, ışıma, AgX ton eşleme).
Arayüz 1920x1080 tabanlıdır, pencere boyuna göre ölçeklenir.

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
döndür (bırakılan açıda kalır) · tekerlek yakınlaştır. Sol tık: yürü / raftan al · ofise tık: Depo yönetimi · Esc: pencereyi kapat ·
Boşluk: duraklat · 1/2/3: 1x/2x/4x.

Görsel kontrol: `godot --path . --script res://tools/screenshot.gd -- <klasör>` sahneyi açıp
ekran görüntüleri kaydeder. `tools/daylight_shots.gd` aynı şekilde HD kalitede gün içindeki
saatlerin (10:00–19:00) görüntülerini alır; akşam ışığını karşılaştırmak için.

## Görünüm ve arayüz

- **Arayüz** (Claude Design taslağından): açık krem tema `src/ui/ui_style.gd`, kodla çizilen simgeler
  `src/ui/icon.gd`. Üstte kartlı bar (kasa, memnuniyet, saat, hız, açık sipariş, firma alım saatleri),
  solda sipariş paneli, "Depo yönetimi" penceresinde Stok · Otomasyon · Raflar · Depo ve seviye sekmeleri,
  dişli altında kayıt ayarları.
- **Yazı tipi:** Rubik (değişken ağırlık, `assets/fonts/Rubik.ttf`, SIL OFL 1.1 — `assets/fonts/OFL.txt`); arayüzde ve 3B yazılarda.
- **3B modeller** (`assets/models/design/`, 70 GLB, projeye ait — `assets/LICENSE-ASSETS.md`): Claude Design ile
  proje için üretildi. Raf ürünleri, otoparktaki arabalar ve koniler, bant üstündeki tarayıcı kapı, ofis mobilyası,
  malzeme rafı ve depo süsleri; 2. turda kamyon, çalışanlar, robotlar, depo rafı, paketleme masası,
  konveyör ve ayırıcı, makineler, palet, koli, lambalar, ağaçlar; 3. turda yol tüneli, çöp konteyneri, rampa tamponu, su sebili, tel ve ahşap çit (dosya yoksa kodla çizim yedek kalır). Pivot/ölçek standardı ve kayıt `assets/models/model-manifest.json` ile
  `docs/art_direction_models.md` içinde; boyutlar: `tools/inspect_models.gd`. Promptlar: `docs/claude_design_promptlari.md`, `docs/claude_design_promptlari_2.md`, `docs/claude_design_promptlari_3.md`.
- **Dokular** (`assets/textures/`, kodla üretildi): firma logoları (martı, çınar yaprağı, kutu) —
  firma tabelasında, zeminde soluk büyük logo olarak ve kamyon kasası kaplamasında; cilalı beton zemin.
- **Raf ürünleri okunurluk ölçeğinde:** her ürün rafın bir bölmesini dolduracak boyuta getirilir
  (`ProductModels._display`); yassı ürünler arkaya yaslanmış dik durur.
- **Paketleme masası** güneyden (kamera tarafından) kullanılır; yakın planda kamera güneydoğudan bakar.
  Ürünler kutuya ızgara halinde, sığacak boyutta dizilir. Kargo etiketi kutunun ön yüzünü kaplar
  (firma, alıcı, şehir, sipariş kodu, barkod); banttaki ve paletteki koliler etiketli görünür.
- **Tabela yazıları** (`Props.fit_text`) levhaya sığacak kadar küçülür.
- **Esc menüsü** (`src/ui/pause_menu.gd`): oyun durur; Devam et, Kaydet, görüntü ve ses ayarları,
  Lisanslar (`src/ui/licenses_screen.gd`; kayıt: `docs/lisans_kaydi.md`), Yeni oyun, Oyundan çık (önce kaydeder).
- **Sesler** (`src/game/sfx.gd`, `assets/sounds/`, kodla sentezlendi): düğme tıkı, sepete ürün,
  kutu, bant, etiket yazıcı, banda gönderme, para, yeni sipariş, seviye atlama, kamyon motoru,
  geri vites bipi, kabin kapısı; yumuşak döngülü ortam sesi ve sakin lo-fi arka plan müziği.
  Ana ses / müzik / efekt / ortam düzeyleri ayarlanır.
- **Arayüz boyutu** (Küçük / Orta / Büyük; varsayılan Orta = %85) yalnızca 2B arayüzü ölçekler.
- **Işık:** AgX ton eşleme, sis yok; salon lambaları aşağı bakan spot ışıklar (zeminde ışık havuzu).
- **Gün ışığı:** 15:30'dan sonra altın saat, 17:00 gün batımı, 18:00 mavi alacakaranlık; lambalar
  16:00'dan itibaren güçlenir. Gölgeleri yumuşatan dolgu ışığı var.
- **Otomatik tedarik:** stok + yoldaki 5 adede inince (`auto_supply_at`) 10 adet sipariş verilir.
- **Tedarik takibi:** üst barda TEDARİK kartı en yakın tırın geliş saatini ve geri sayımı gösterir (+N: yoldaki diğerleri, üzerine gelince hepsinin listesi). Aynı anda gelen tedarikler tek tırla ve tek mesajla gelir; ardışık tırlar sıraya girer, üst üste binmez.
- **Tek tedarik tırı:** yolda tır varken verilen her tedarik siparişi (otomatik olanlar dahil) o tıra eklenir; hepsi birlikte gelir.
- **Yükleme:** kamyon geri geri kapıya yanaşır, şoför iner, arka kapıları açar ve rampadaki kolileri (çoksa birkaçını kucaklayarak, en fazla 6 seferde) kasaya taşır; kapıları kapatıp gider. Koliler taşınana kadar rampada görünür, kazanç mesajı yükleme bitince çıkar. `tools/verify_truck_load.gd` bu sahneyi başsız doğrular.
- **Teslim saati = kargo alımı:** her siparişin son saati, firmasının sipariş geldikten en az 90 dk (`order_prep_minutes`) sonraki ilk alımıdır. O gün yetişecek alım kalmadıysa (firma kapandıysa) ertesi günün alımına aktarılır; gece gecikme sayılmaz. Kamyonun bandı beklediği dakikalar da gecikme sayılmaz. Eski kayıtlardaki açık siparişlerin süresi yüklenirken buna göre uzatılır.
- **Kargo alımı:** kamyon alım saatinde gelir; bantta kendi firmasının paketi varsa onlar rampaya inene kadar (en fazla bant süresi, 10 dk) bekler. Rampa dolu diye bant ucunda bekleyen paketleri de alır.
- **Stoka göre sipariş:** müşteri yalnızca açık siparişlere ayrılmamış stoğu (raf + mal kabul) olan ürünleri, en fazla o kadar adet sipariş eder.
- **Yanlış ürünü bırakma:** sepette siparişte olmayan ya da fazla alınan ürün kartta kırmızı "✗ fazla" etiketiyle görünür. O ürünün rafına tıklayınca (ya da herhangi bir rafa sağ tıklayınca) bir adet geri konur; "Fazlaları bırak" düğmesi hepsini rafına döndürür.
- **Ayarlar → Görüntü:** tam ekran ve grafik kalitesi (Dengeli / HD: 4x MSAA, 8K yumuşak gölge, yansıma,
  yüksek SSAO); `user://settings.cfg` dosyasında saklanır (`src/game/graphics_settings.gd`).
- Toplanacak ürünün rafında kartın çevresinde sarı çerçeve ve ok yanar (havada yazı yok); toplanan
  ürünler el arabasında görünür. Kamyon yanaşınca şoför iner, kasanın arkasına yürür ve geri biner.
- **3B:** çoğu nesne kodla; düşük poligonlu nesneler `src/game/props.gd`, bina ve çevre
  `src/game/building.gd`. Statik parçalar malzemeye göre tek ağda birleştirilir (`Props.bake`).
  Kameraya bakan duvarlar alçalır.
- **Sabit salon** (22x13, genişletme yok): arkada üç sıra 12 raf yeri (5 raf hazır, gerisi Raflar
  sekmesinden satın alınır), ön solda camlı ofis (tıklayınca Depo yönetimi), yanında paketleme masası,
  masadan doğuya yatay bant, bandın sonunda ayırıcı omurgası ve her firmaya inen kızaklar, doğu
  duvarı boyunca 4x3 firma alanları; mal kabul arka duvarda. Kargo kamyonları doğudaki sahadan kapılara,
  tedarik kamyonu binanın arkasından dolanıp arka kapıya geri geri yanaşır. Kilitli genişleme alanları
  dışarıda çitli arsa olarak görünür, satın alınınca betonlanır.
- **Kargo firmaları:** Martı baştan anlaşmalı; Çınar (2.000 ₺, en az 3★) ve Şimşek (6.000 ₺, en az 4★) ile
  Depo yönetimi → Kargo firmaları sekmesinden anlaşılır. Kendi kargo firmanı 8.000 ₺'ye kurup adını sen
  verirsin; ad rampa tabelasında, kamyonda, etikette ve raporlarda görünür, sonradan değiştirilebilir.
- **Işık:** tavandan sarkan 15 sıcak lamba gündüz de yanar, akşam güçlenir; güneş mesai boyunca döner ve
  renk değiştirir, akşam dışarısı kararır. Rafların önü koridor olarak boyanır (sarı şerit, koridor
  harfi); fare altındaki nesnenin dış çizgisi sarı çizilir.
- **Ekranlar:** ofis camında canlı sipariş panosu (`src/game/live_board.gd`: en acil 5 sipariş, günün
  sayıları, firma kamyonlarına kalan süre) ve masada küçük ekran (`src/game/table_screen.gd`: sipariş,
  kalemler ✓, önerilen kutu, sıradaki adım). İkisi de SubViewport'tan sahneye doku olarak basılır.
- **Tedarik:** adetle sipariş (adetler kolilere bölünür), otomatik tedarik anahtarı (stok + yoldaki
  eşiğin altına inince sipariş). **Siparişler:** K-gün-sıra numarası, teslimde 1-5 yıldız, son gönderilenler.
  Bant firma alanlarına ayırma kollarıyla dağıtır.
- **Paketleme masası:** masaya gelince kamera açısını bozmadan masaya yaklaşır, panel ekranın altında
  açılır. Masada ürünler durur; kutu seçilince açık kutu belirip ürünler içine dizilir, bantlayınca
  kapaklar kapanır, etiket kutunun üstüne yapışır (`src/game/pack_view.gd`). Bitince kamera eski yerine döner.
- **Otomasyon** (`src/core/automation.gd`, çalışan sistemi yerine): sırayla alınan altı adım.
  Bant makinesi (kutu seçilince bantlar) → etiket otomatı (etiketleyip banda koyar) → toplayıcı robot
  (alım saati en yakın siparişi 30 dk'da toplayıp bekleme alanına bırakır, boşken koli dizer) →
  paketleme robotu (bekleme alanındaki sepeti 15 dk'da en küçük kutuya koyup banda verir) → şarj istasyonu →
  ikinci toplayıcı robot (seviye 7, 6.500 ₺; ilk robot meşgulken ayrı siparişleri toplar).
  Süreler `balance` içinde; eski kayıtlardaki çalışanlar yüklenirken kaldırılır.
  Robotlar her işte yıpranır: %50 altında yavaşlar, 0'da arızalanır. Otomasyon sekmesindeki "Bakım"
  düğmesi parayla onarır ya da bir çalışan **Teknisyen** rolüne alınır.
- **Ar-Ge** (`src/core/research.gd`, seviye 6): Depo yönetimi → Ar-Ge sekmesinde üç dallı kalıcı araştırma
  ağacı (otomasyon, operasyon, müşteri). Bir anda tek araştırma; bedel başta ödenir, 2–4 gün sonra biter.
- **Ürün çıkarma** (`src/core/product_launch.gd`, seviye 5): Yeni ürün sekmesinde katalog dışı ürüne numune al,
  talebi gör, lansman yap; satmazsa tasfiye et.
- **Yatırımlar, prestij ve vergi** (`src/core/investments.gd`): Yatırımlar sekmesinde seviye 10'da dört büyük kalıcı
  yatırım (45.000–120.000 ₺; kira, robot süresi, paketleme süresi, ödeme) ve seviye 8'den itibaren beş prestij alımı
  (12.000–40.000 ₺; yalnız görünüm: saksılar, dinlenme köşesi, ağaçlar, aydınlatma, altın tabela). Gün sonunda teslim
  başına 12 ₺ işletme gideri, seviye 6'dan itibaren günlük kârın 3.000 ₺ üstünden %20 kurumlar vergisi kesilir.
  Seviye 10'da ulusal TV reklamı (30.000 ₺).
- **Kurumsal sözleşmeler** (`src/core/corporate.gd`, seviye 8): Sözleşmeler sekmesinde 3 günde bir iki teklif
  ("N gün içinde X ürününden K kurumsal sipariş"). Kabulde teminat ödenir; kurumsal siparişleri robot işlemez
  (oyuncu ya da usta çalışan). En çok 1 gecikmeyle bitirince ödül + teminat ve itibar puanı; fazla gecikme ya da
  stok yetmemesi teminatı yakar, memnuniyeti düşürür. Beş itibar kademesi sözleşmeleri büyütür: seviye 10'dan
  sonra süren uzun hedef (iyi oyuncu en üst kademeye ≈53. günde ulaşır).
- Arayüz akışı doğrulaması: `godot --headless --path . --script res://tools/verify_ui.gd`

## Yeni oyuncu: profil ve öğretici

- **Profil** (`src/core/profile.gd`, ekran `src/ui/profile_screen.gd`): yeni oyunda (ve profili olmayan
  eski kayıtlarda) ad, karakter (erkek/kadın, döner 3B önizleme) ve depo adı sorulur; oyun bu sırada durur.
  Depo adı boş bırakılırsa addan öneri ("Ayşe Kargo") kullanılır. Kayıtta `profile` alanında saklanır.
- **Depo adı** kuzey duvarındaki tabelada (Türkçe büyük harf, levhaya sığdırılır) ve üst barda yazar.
- **Kadın karakter:** `Props.person(..., female = true)` — saç, at kuyruğu, biraz dar omuz.
- **Öğretici** (`src/core/tutorial.gd`, kart `src/ui/tutorial_card.gd`): 7 adım; karşılama ve kamera
  "Devam" ile, sipariş seçme → toplama → masa → paketleyip banda verme oyuncu yaptıkça kendiliğinden geçer.
  İlk sipariş 2 dakikada gelir. Atlanabilir; adım kayıtta `tutorial` alanında saklanır.
- **Logo:** `assets/logo/kargola_mark.svg` (Claude Design'da tasarlanan "Hızlı kutu"); profil ekranında.
- **Uygulama simgesi:** `assets/logo/kargola_icon.svg` (32 px ve altı için `kargola_icon_small.svg`).
  `godot --headless --path . --script res://tools/make_icons.gd` bunlardan `icon.png` ve
  `installer/kargola.ico` (16–256 px) üretir; exe, kısayollar ve kurulum bu simgeyi kullanır.
- Görsel kontrol: `godot --path . --script res://tools/profile_shots.gd -- <klasör>` (oyuncu kaydına dokunmaz).

## Memnuniyet, günlük hedefler ve borç

- **Memnuniyet etkisi** (`src/core/reputation.gd`): yıldız sipariş aralığını ölçekler. 3 yıldız nötr;
  5 yıldızda aralık ×0,8 (%25 daha sık sipariş), 0 yıldızda ×1,6. Zamanında teslimde 4 yıldızdan itibaren
  %5, 4,5'tan itibaren %10 bahşiş (bedele eklenir, gün raporunda ayrı satır). Üst bardaki memnuniyet
  kartının ipucu güncel etkiyi yazar. Çevrimdışı hesap da aynı çarpanı ve bahşişi kullanır.
- **Günlük hedefler** (`src/core/daily_goals.gd`, kart `src/ui/goals_card.gd`): her gün iki hedef
  (N siparişi zamanında teslim et · teslimattan ₺N kazan · en az N teslim ve hiç gecikme yok), üç günde bir döner.
  Hedef ve ödül (para + XP) seviyeyle büyür; rastgelelik kullanmaz, sipariş akışını değiştirmez.
  Tutunca ödül hemen verilir; gecikmesizlik gün sonunda kesinleşir. Kart sağ üstte (öğretici sürerken gizli),
  sonuçlar gün raporunda. Kayıtta `goals` alanı; eski kayıtlarda günün hedefleri yeniden üretilir.
- **Borç:** kasa gün sonunda eksideyse (kiradan sonra) borca %5 faiz işler (`debt_interest`); gün raporunda
  "Borç faizi" satırı ve uyarı, üst barda kasa kartının ipucu.
- **Kilitlenme önleme:** yeni gün başlarken açık sipariş, yolda tedarik ve serbest stok yoksa ve kasa bir koliye
  yetmiyorsa tedarikçi rafı olan en ucuz 3 üründen 10'ar adet veresiye gönderir (`rescue_units`,
  `rescue_products`); bedel kasadan düşer.
- **Son seviyeler:** 9. seviyede Akıllı Saat, 10. seviyede Kahve Makinesi açılır.
- Görsel kontrol: `godot --path . --script res://tools/goals_shots.gd -- <klasör>` (oyuncu kaydına dokunmaz).

## Seviye ve kayıt

- **Seviye:** 10 depo seviyesi; XP eşikleri, ürün/firma açılışları ve raf fiyatları (`rack_price`,
  `rack_price_step`) `data/game_data.json` içinde. Mantık: `src/core/progression.gd`.
- **Kayıt biçimi:** `src/core/save_game.gd`. Dosyada `version` (biçim), `game_version` ve
  `saved_at` bulunur. Eski biçimler `migrate()` ile güncellenir, bozuk dosya `validate()` ile
  çökmeden reddedilir. Serbest inşa dönemindeki (salon öncesi) kayıtlar yüklenmez, yeni oyun başlar. RNG durumu metin olarak, Godot'nun JSON okuyucusunun yuvarladığı
  ondalıklar `f64:<bitler>` olarak saklanır; böylece yüklenen oyun birebir aynı devam eder.
- **Otomatik kayıt:** `user://kargola_save.json` — gün sonunda, yeni
  günde, 2 dakikada bir, pencere odaktan çıkınca. Önceki kayıt `.bak.json` olarak saklanır.
  Yayınlanan oyun `%APPDATA%\Godot\app_userdata\Kargola`, editörden/komut satırından çalışan geliştirme
  sürümü `%APPDATA%\Kargola-Gelistirme` klasörünü kullanır (`project.godot` içinde `.editor` ayarı); testler gerçek kayda dokunmaz.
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

### Denge simülatörü

```powershell
& $env:GODOT --headless --path . --script res://tools/balance_sim.gd -- 15 1 2 3
& $env:GODOT --headless --path . --script res://tools/balance_sim.gd -- 15 1 2 3 --sloppy=0.3 --csv sim.csv
& $env:GODOT --headless --path . --script res://tools/balance_sim.gd -- 30 1 2 3 --ads=regional_ad --workers=2
```

`tools/balance_sim.gd` oyunu sahnesiz, bir botla N gün (varsayılan 15; ardından tohumlar, varsayılan 1 2 3)
oynatır: alım saati en yakın siparişi toplar ve paketler (yürüyüş ve paketleme süresi sayılır), stok
azalınca tedarik verir, parası yettikçe yeni ürünlere raf ve sırayla otomasyon alır. Tohum başına gün gün
tablo (sipariş, geç, kazanç, bahşiş, hedef ödülü, gider, kasa, seviye, ★, hedefler Z/K/G ✓✗) ve özet
(seviye 2/5/10 günü, en düşük kasa, borçlu gün, hedef tutma oranı) yazar. `--sloppy[=oran]` siparişlerin
bir kısmını bilerek geciktiren yavaş oyuncuyu, `--ads[=plan]` reklam bitince yenisini başlatan
(varsayılan `local_ad`), `--workers=N` parası yettikçe N çalışana kadar işe alan oyuncuyu oynatır
(bot haftalık yükseltme teklifinden parası yetenini alır; `--no-upgrades` almaz; robot durumu %35'in altına
inince parayla bakım yaptırır, `--technician` bunun yerine bir teknisyen tutar; Ar-Ge açılınca başlatılabilen en ucuz araştırmayı başlatır,
`--no-research` başlatmaz; ürün çıkarmada numune alır, talebi orta/yüksek olanın lansmanını yapar,
`--no-launch` yapmaz; kurumsal sözleşme teklifinin küçüğünü teminatı yetiyorsa kabul eder, `--no-deals` etmez;
büyük yatırım ve prestij alımlarını ucuzdan pahalıya yapar, `--no-invest` yapmaz);
`--csv <yol>` gün satırlarını CSV olarak yazar. Giderlere maaş ve reklam da girer; "meşg" sütunu botun
gün içinde meşgul olduğu oranı, takvimdeki kampanyalar notlarda görünür.
Kayıt dosyalarına dokunmaz; `data/game_data.json`'daki değerleri değiştirip yeniden çalıştırarak karşılaştır.

## Erken Erişim sürümü (Windows kurulum dosyası)

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_release.ps1
```

Testleri çalıştırır, oyunu `build/windows/Kargola.exe` (tek dosya, veri içinde) olarak dışa aktarır ve
Inno Setup 6 ile `build/installer/Kargola-<sürüm>-ErkenErisim-Kurulum.exe` kurulum dosyasını derler.
Kurulum yönetici izni istemez (`%LOCALAPPDATA%\Programs\Kargola`), Başlat menüsü ve isteğe bağlı
masaüstü kısayolu ekler, Program Ekle/Kaldır'dan kaldırılır, başta erken erişim notunu
(`installer/erken_erisim.txt`) gösterir. Sürüm `project.godot` içindeki `config/version`'dan okunur;
oyunda üst barda "ERKEN ERİŞİM" etiketi, pencere başlığında ve Esc menüsünde sürüm yazar
(`src/core/build_info.gd`). Gerekenler: Godot 4.7.2 Windows dışa aktarım şablonları, Inno Setup 6.
Exe simgesi ve dosya bilgileri dışa aktarırken Godot'un kendisi tarafından yazılır (`application/modify_resources`,
rcedit gerekmez); exe, kısayollar ve kurulum dosyası Kargola simgesini (`installer/kargola.ico`) kullanır.
