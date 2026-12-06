# Kargola — açık kaynak araştırması (4 Aralık 2026)

Dört Sonnet ajanının web araştırmasının birleştirilmiş özeti. Hiçbir dosya indirilmedi, hiçbir araç
Kargola üzerinde denenmedi. Web bilgileri ajanların okuduğu sayfalara ve arama özetlerine dayanır;
bir şeyi almadan ya da koda dökmeden önce bağlantıdan teyit et. **(yerelde doğrulandı)** yazanlar
bu depoda ayrıca kontrol edildi. **?** = doğrulanmadı.

## Önce yapılacaklar

| Sıra | İş | Neden | Emek |
|---|---|---|---|
| 1 | Kaynağı belirsiz modellerin lisansını netleştir | Depo herkese açık, satışa da gidecek | Küçük |
| 2 | ✅ Kaydı atomik yaz (`SaveIO.save_local`, `tests/test_save_io.gd`); eski sürüm örnek kayıtları açık | Erken erişimde oyuncu kaydını korur | Küçük |
| 3 | Ekonomi: ✅ seviyeyle artan kira ve hedefler (ekonomi turu); ✅ haftalık yükseltme, robot bakımı ve Ar-Ge ağacı harcama yeri | Kasa hızlı büyüyor | Orta |
| 4 | Yeni mekanik: pazaryeri komisyonu → verim paneli → ✅ toplu toplama (bir turda 2–3 sipariş) → iade | Derinlik | Orta |
| 5 | İngilizce ve Steam kararı | Yerelleştirme geciktikçe pahalılaşır | Orta–büyük |

## 1. Lisans riski (yerelde doğrulandı)

- `fire_extinguisher.glb`, `free_pack_boxes.glb`, `hand_truck.glb`, `lowpoly_objects_pack.glb` ve
  `shelves_double/scene.gltf` üst verisinde üretici `fab-model-conversion` (büyük olasılıkla Fab).
- `books_lowpoly.glb`, `cafe_cup.glb`, `headphones.glb` (Blender dışa aktarımı) ve `phone/` için
  depoda yazar/lisans kaydı yok. `model-manifest.json` yalnız üç Kenney ürününü kapsıyor.
- `github.com/fehmikalmaoglu-svg/kargola` deposu **herkese açık**. Fab lisansları genelde oyunda
  kullanıma izin verip ham dosyanın yeniden dağıtımını kısıtlar; her modelin kendi lisansına bak.
- ✅ Kullanılmayan `lowpoly_objects_pack.glb` ve `phone/` silindi (git geçmişinde duruyorlar).
- Yapılacak: her modelin indirildiği sayfayı bul, manifest ya da `CREDITS` dosyasına ad, yazar, URL,
  lisans, tarih yaz. Bulunamayanı CC0 karşılığıyla değiştir. Gerekirse depoyu gizliye al
  (geçmiş commit'ler ve olası çatallar ayrıca düşünülmeli).

## 2. Açık kaynak oyun ve kod referansları

MIT: kod alınabilir (lisans metni korunur). **GPL: kod kopyalama ya da satır satır çevirme**; yalnız fikir al.

| Proje | Lisans | Öğrenilecek |
|---|---|---|
| [CorsixTH](https://github.com/CorsixTH/CorsixTH) | MIT | Personel iş dağıtıcısı, eski kayıt yükseltme |
| [Deepholm](https://github.com/sterium-ai/deepholm) (Godot 4.7; küçük, yeni) | MIT | İş kuyruğu, rezervasyon, deterministik test |
| [Factory Core Lite](https://github.com/openclawaimac/godot-factory-core-lite) (Godot 4.7; yeni) | MIT / CC0 | Bant sıkışması (geri basınç), deterministik bant |
| [shapez.io](https://github.com/tobspr-games/shapez.io) | GPL-3.0 | Bantta "sonraki öğeye mesafe" modeli |
| [OpenTTD](https://github.com/OpenTTD/OpenTTD) · [Widelands](https://github.com/widelands/widelands) | GPL | Yük dağıtımı, arz/talep/taşıma ayrımı |
| [Golf Tycoon](https://github.com/GolfTycoon/Golf-Tycoon) (Godot) | GPL-3.0 | Kredi, günlük hesap, yıldızın talebe etkisi |
| [Maaack Game Template](https://github.com/Maaack/Godot-Game-Template) | MIT | Tuş atama, ayarlar, sahne yükleyici (parça parça) |
| [LimboAI](https://github.com/limbonaut/limboai) | MIT benzeri | Davranış ağacı (şart değil) |

Olgun, açık kaynak bir Godot depo ya da market tycoon'u bulunamadı.

Kargola'ya uyarlama:
- **Tek iş kuyruğu:** topla/paketle/taşı/ikmal; puan = yol + aciliyet + bekleme süresi; arayüzde
  "neden bekliyor" (stok yok, masa dolu).
- **Kayıt:** ✅ `SaveIO.save_local` artık geçici dosyaya yazar → geri okuyup doğrular → yerine taşır;
  asıl kayıt bozuksa sağlam yedeğin üzerine yazmaz.
- **Simülatör:** ✅ çok tohumlu koşu ve reklam/kampanya/çalışan botları var; sınır aşılınca kırılan
  denge testi açık.

## 3. Ücretsiz varlıklar

NC, ND, SA alma. Pixabay ve "royalty free" CC0 değildir. Poly Pizza'da lisans model başına değişir.
Stil uyumu tahmindir.

| İhtiyaç | Kaynak | Lisans |
|---|---|---|
| Bant | [Kenney Conveyor Kit](https://kenney.nl/assets/conveyor-kit) | CC0 |
| Çalışan, kurye | [Kenney Mini Characters](https://kenney.nl/assets/mini-characters-1) · [Quaternius Worker](https://poly.pizza/m/Yg2bQZO6Hj) | CC0 |
| Animasyon | [KayKit Character Animations](https://kaylousberg.itch.io/kaykit-character-animations) | CC0 |
| Robot | [Quaternius LowPoly Robot](https://quaternius.itch.io/lowpoly-robot) | CC0 |
| Dekor | [KayKit Prototype Bits](https://kaylousberg.itch.io/prototype-bits) · [Furniture Bits](https://kaylousberg.itch.io/furniture-bits) | CC0 |
| Koli, palet | [Package](https://poly.pizza/m/mWkgWyrCfM) · [Pallet](https://poly.pizza/m/cUAsYHDqfD) | CC0 |
| Ürün: çanta, su ısıtıcı, hoparlör | [Backpack](https://poly.pizza/m/2g9Jm7kvIU) · [Kettle](https://poly.pizza/m/vhYEWaQZvT) · [Speaker](https://poly.pizza/m/GWfUJDmiOO) | CC0 |
| Forklift, transpalet | [Forklift](https://poly.pizza/m/DTQBuenKJY) · [Pallet Truck](https://poly.pizza/m/snDq7v3GRO) | CC-BY 3.0 (atıf) |
| Arayüz ve darbe sesleri | [Interface](https://kenney.nl/assets/interface-sounds) · [Impact](https://kenney.nl/assets/impact-sounds) · [Jingles](https://kenney.nl/assets/music-jingles) | CC0 |
| Karton sesi | [Freesound 443043](https://freesound.org/people/AmberdeMeillon/sounds/443043/) · [364740](https://freesound.org/people/newagesoup/sounds/364740/) | CC0 |
| Müzik | [Tallbeard Music Loop Bundle](https://tallbeard.itch.io/music-loop-bundle) | CC0 |
| İkon | [Kenney Game Icons](https://kenney.nl/assets/game-icons) (CC0) · [Lucide](https://lucide.dev/license) (ISC) · [game-icons.net](https://game-icons.net/faq.html) (CC-BY) | karışık |
| Doku | [ambientCG](https://docs.ambientcg.com/license/) · [Poly Haven](https://polyhaven.com/license) | CC0 |

Koli bandı, forklift, kamyon, konveyör sesi ile boya seti, kalem seti, şarj adaptörü modeli için
doğrulanmış CC0 kaynak bulunamadı.

## 4. Godot araçları

| Araç | Lisans | Karar |
|---|---|---|
| Yerleşik PO/POT ([belge](https://docs.godotengine.org/en/stable/tutorials/i18n/localization_using_gettext.html)) | MIT | İngilizce planlanıyorsa şimdi. `src` içinde henüz `tr()` yok (yerelde doğrulandı) |
| [butler](https://github.com/itchio/butler) · [setup-godot](https://github.com/chickensoft-games/setup-godot) | MIT | Şimdi: mevcut CI'a Windows dışa aktarım ve itch yükleme |
| [sentry-godot](https://github.com/getsentry/sentry-godot) | MIT | Açık rızayla; kişisel veri gönderme, KVKK metni. Kota ve koşullar ? |
| [godot-debug-menu](https://github.com/godot-extended-libraries/godot-debug-menu) | MIT | Yalnız geliştirmede FPS ölçümü; MultiMesh ancak ölçüm gerektirirse |
| [GodotSteam](https://codeberg.org/godotsteam/godotsteam/releases) | MIT (SDK tescilli) | Steam kararından sonra |
| [controller_icons](https://github.com/rsubtil/controller_icons) | MIT / CC0 | Kumanda desteğiyle birlikte; 4.7 uyumu ? |
| GUT, GdUnit4 | MIT | Gerek yok, kendi test koşucusu yeterli |

- ✅ CI ve `tools/run_tests.ps1` çıktıda `SCRIPT ERROR` arıyor (Godot bu durumda 0 ile çıkıyor — yerelde
  doğrulandı). `run_tests.ps1 -Scene` sahne denetimlerini de çalıştırır; `build_release.ps1` bunu kullanır.
- İmzalama: [Microsoft karşılaştırması](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options).
  Store'da MSIX imzası ücretsiz (Godot çıktısıyla denenmedi); doğrudan dağıtımda OV sertifika yaklaşık
  150–300 $/yıl. [SignPath](https://signpath.org/terms.html) yalnız açık kaynak lisanslı projelere.

## 5. Rakipler

| Oyun | Fiyat / olumlu | Beğenilen | Şikâyet |
|---|---|---|---|
| [Parcel Simulator](https://store.steampowered.com/app/2424010/Parcel_Simulator/) | 9,29 $ (kaynaklar çelişkili) / %91 | Otomasyon, mizah | Zahmetli bant, zayıf geç oyun |
| [Cargo Simulator](https://store.steampowered.com/app/3573430/Cargo_Simulator/) | 6,59 $ / %70 | Kolay öğrenme | Tekrar, sorunlu çalışanlar, hata |
| [Supermarket Simulator](https://store.steampowered.com/app/2670630/Supermarket_Simulator/) | 9,99 $ / %92 | Fiyatlama, online sipariş, co-op | Derinlik, XP/para dengesi, hata |
| [E-Commerce Simulator 2025](https://store.steampowered.com/app/3291290/ECommerce_Simulator_2025) | 3,99 $ / %32 | Fikir | Hata, anlatılmayan kontroller |

Çıkarım: ayrışma alanları geç oyun hedefi, sonucu olan cezalar, görünür verim istatistiği, güvenilir
robot/çalışan. Fiyat için 6–10 $ bandı ve bölgesel TL fiyatı makul görünüyor.

## 6. Gerçek e-ticaretten mekanikler

Olgular: 2025'te Türkiye'de e-ticaret ödemelerinde kapıda ödeme %3,5
([Ticaret Bakanlığı](https://ticaret.gov.tr/duyurular/turkiyede-e-ticaretin-gorunumu-raporu-yayinlandi-12-05-2026));
mesafeli satışta istisnalarıyla 14 gün cayma hakkı
([yönetmelik](https://www.lexpera.com.tr/mevzuat/yonetmelikler/mesafeli-sozlesmeler-yonetmeligi));
pazaryeri komisyonu kategoriye göre değişiyor, kaynaklar tutarsız
([İdeaSoft](https://www.ideasoft.com.tr/trendyol-komisyon-oranlari/));
ABC yerleşimi bir [MIT çalışmasında](https://ctl.mit.edu/sites/ctl.mit.edu/files/theses/exec%2Bsummary_final.pdf)
simülasyonda yaklaşık %28 yol tasarrufu sağladı.

| # | Mekanik (öneri) | Değer / emek |
|---|---|---|
| 1 | Pazaryeri (komisyonlu, çok sipariş) / kendi site (reklam gerekir) | Yüksek / düşük |
| 2 | İade masası: kontrol et → rafa, indirimli sat ya da hurda | Yüksek / orta |
| 3 | Toplu toplama: arabada 2–4 göz, tek tur (#6 çoklu iş) | Yüksek / orta |
| 4 | ABC yerleşimi, satış hızı rozeti, sipariş başı süre | Yüksek / düşük–orta |
| 5 | 11.11, bayram öncesi yığılma, bayramda kargo yok, okul açılışı | Orta–yüksek / düşük |
| 6 | Hasarlı koli: kutu ve dolgu seçimi | Orta / düşük |
| 7 | Dalga planı: kargo alımına göre robot önceliği | Orta / orta |
| 8 | ✅ Ürün çıkarma (#29): numune → ilan/reklam → talep → tut ya da tasfiye et | Yüksek / yüksek |
| 9 | Kapıda ödeme (nadir): ek ücret, geç tahsilat, reddetme | Düşük–orta / düşük |

2027 bayramları: Ramazan 9–11 Mart, Kurban 16–19 Mayıs
([kaynak](https://www.cnnturk.com/turkiye/2027-resmi-tatiller-takvimi-dini-bayramlar-resmi-tatil-gunler-ne-zaman-2027-ramazan-ve-kurban-bayrami-tarihleri-3447415);
başka bir kaynak Kurban için farklı gün veriyor).

## 7. Ekonomi dengesi

İlkeler: harcama yerleri gelirle birlikte büyümeli
([Machinations](https://machinations.io/articles/what-is-game-economy-inflation-how-to-foresee-it-and-how-to-overcome-it-in-your-game-design));
tekrar alınan şeylerde maliyet `taban × r^adet`
([Pecorella](https://gamedeveloper.com/design/the-math-of-idle-games-part-i));
kendiliğinden tutan günlük hedef zayıftır
([Deconstructor of Fun](http://www.deconstructoroffun.com/blog//2016/07/the-making-of-mechanic-daily-goals.html)).

Ekonomi turundan sonra kira seviyeyle artıyor (80 → seviye 10'da 530 ₺) ve hedefler ortalama oyuncuda
≈%75 tutuyor; ayrıntı `inceleme_ve_plan.md` → "Ekonomi turu ölçümü". Geç oyunda harcama yeri hâlâ yok.

Simülatörde denenecek öneriler:
1. Kira = taban + bölge + raf; otomasyona günlük bakım (fiyatın %1–2'si); paketleme malzemesi ve komisyon.
2. Büyük harcamalar: otomasyonun 2.–3. kademesi, ikinci bant, kargo filosu, ürün çıkarma, kozmetik.
3. Ölçüt: orta oyunda kasa 3–7 günlük gider; sıradaki büyük alım 2–4 oyun günü.
4. Hedefler son 5 günün medyanına bağlansın: kolay ×0,9, normal ×1,1, iddialı ×1,3; alt ve üst sınırla.
5. Yeni hedef türleri: tek turda 3 sipariş, doğru kutu serisi, iadesiz gün.
6. ✅ `--sloppy` oyuncuda borç sarmalı ölçüldü: 30 günde 27 borçlu gün, kasa ≈0 (bilinçli ceza).

---

# İkinci tur (4 Aralık 2026, dört Sonnet ajanı)

Yine hiçbir dosya indirilmedi. Lisanslar ajanların okuduğu sayfalardan; Poly Pizza arama sayfaları lisans
göstermediği için yalnız tek tek açılan model sayfaları "doğrulandı" sayıldı. Almadan önce sayfadan teyit et.

## A. Elimizdeki 7 modelin kaynağı

Sonuç zayıf: arama motorları Fab/Sketchfab'i iyi dizinlemiyor; düğüm adlarıyla eşleşme çıkmadı.
- `free_pack_boxes`: olası aday Fab'de ücretsiz "Wood Box Pack" (Abandoned World), https://fab.com/s/696d5d906be6 —
  lisans alanı boş görünüyor, ağ adları uyuşmuyor. Güven düşük–orta.
- Diğer 6 model: bulunamadı. `hand_truck` için bulunan Sketchfab "Hand Truck PBR" ücretli, bizimki değil.
- Fab lisansları ([resmi sayfa](https://dev.epicgames.com/documentation/en-us/fab/licenses-and-pricing-in-fab),
  [EULA](https://www.fab.com/eula)): ücretsiz varlık ya **CC-BY** (ham dosya paylaşımı ve ticari kullanım serbest,
  atıf şart) ya da **Standard** (oyunun içinde ticari dağıtım serbest; varlığı tek başına dağıtmak yasak).
  Standard lisanslı ham dosyayı herkese açık depoda tutmak bu yasağa girebilir (yorum, hukuki görüş değil).
- Öneri: kaynağı bulunamayan modeller için aşağıdaki CC0 karşılıklara geç; Standard çıkanları depodan çıkar.

## B. CC0 varlıklar (yeni bulunanlar)

| İhtiyaç | Varlık | Lisans | Not |
|---|---|---|---|
| Karton koli seti (`free_pack_boxes` yerine) | [Quaternius Cardboard Boxes](https://poly.pizza/m/V9KbWC8Vd6) | CC0 (sayfada) | Low-poly |
| Koli, sandık, palet, 2 raf | [loafbrr Package Props](https://loafbrr.itch.io/package-props) | CC0 1.0 | Godot 4 hazır, 2K doku; stil daha gerçekçi olabilir |
| Fıçı, kasa, koli | [LoFi3D Cargo](https://philip-erd.itch.io/lofi3d-cargo) | CC0 (bazı dokular başka kaynaktan, ayrıca bak) | PSX tarzı, yalnız .blend |
| Kamyon | [Quaternius Truck](https://poly.pizza/m/cXw6oiFtZ8) | CC0 | Kargo kamyoneti mi, görselden bak |
| Forklift | [Forklift, Chain, Hook and Barrel](https://magicalgothgirrl.itch.io/forklift-chain-hook-and-barrel) | CC0 | PSX low-poly |
| Depo/dükkân dekoru | Kenney Mini Shop, City Kit (Industrial) | CC0 (sayfada) | İçerik indirmeden görülemiyor; önizlemeye bak |
| Konveyör sesi | [Freesound 519027](https://freesound.org/people/Kinoton/sounds/519027/) | CC0 | Gerçek kayıt; döngü için kırp |
| Koli bandı çekme | [Freesound 332225](https://freesound.org/people/mixtus/sounds/332225/) | CC0 | Kısa, kalite sınırlı |
| Barkod bip | [Freesound 202530](https://freesound.org/people/kalisemorrison/sounds/202530/) | CC0 | |
| Kasa sesi | [Freesound 455397](https://freesound.org/people/videofueralle/sounds/455397/) | CC0 | |
| Yazıcı | [Freesound 320008](https://freesound.org/people/DisasterServices/sounds/320008/) | CC0 | Nokta vuruşlu, termal değil |

CC-BY (atıfla kullanılabilir): [Forklift](https://poly.pizza/m/DTQBuenKJY), [Pallet Truck](https://poly.pizza/m/snDq7v3GRO),
[Cargo Truck](https://poly.pizza/m/Fy3WI3uXNQ), [Van](https://poly.pizza/m/aT_24cDaW1a).
**Bulunamadı:** ürün modelleri (boya/kalem seti, şarj adaptörü, akıllı saat, kahve makinesi, kupa, defter,
kulaklık, telefon), yangın tüpü, el arabası, çift taraflı metal raf, şarj istasyonu, AMR robotu; motor ve geri
vites sesi. Kaçınılacak: Michaelvelo koli bandı sesi (NC), JC Sounds (CC BY), Sonniss GDC (açık depoya ham dosya).

## C. Açık kaynak Godot kodu (MIT/BSD)

| İhtiyaç | Proje | Lisans | Godot | Ne alınır |
|---|---|---|---|---|
| Ses yöneticisi | [godot_sound_manager](https://github.com/nathanhoad/godot_sound_manager) | MIT | 4.6+ | Ses havuzu, müzik geçişi, bus — en olgun |
| Gün raporu grafiği | [Chart Designer](https://codeberg.org/VoxelChicken/Godot-ChartDesigner) · [TauPlot](https://godotengine.org/asset-library/asset/5037) | MIT · BSD-3 | 4.4 · 4.5+ | Günlük kazanç çizgi grafiği |
| Başarımlar | [Chief Mints](https://github.com/lunarcloud/chief-mint-godot) | MIT | 4.5 | Yerel dosyalı başarım; Steam'e genişler |
| Yerelleştirme | [Godot Localization Editor](https://github.com/EthanGrahn/godot-localization-editor) | MIT | 4.7 | TR/EN CSV düzenleyici |
| Tuş atama, ayarlar | [Maaack Input Remapping](https://godotengine.org/asset-library/asset/4051) | MIT | 4.3 | Tuş atama arayüzü |
| Kayıt göçü | [SaveState](https://github.com/youssof20/savestate) | MIT | 4.3 | Şema göçü deseni (atomik yazma bizde var) |
| Toast | [EasyNotify](https://github.com/IUXGames/EasyNotify) | MIT | 4.x | Erken sürüm (0.1) |

GPL (yalnız fikir): GodPlot (LGPL). Rezervasyon, tooltip, MultiMesh/LOD için paket yok; yerleşik Godot yeter.
Lisanslar eklenti sayfalarından okundu; LICENSE dosyası almadan önce kontrol edilmeli.

## D. Mekanik önerileri (simülatör sorunlarına göre)

Sorunlar: (1) geç oyun boş, para birikiyor · (2) robotlardan sonra çalışan işe yaramıyor · (3) hata yapan
oyuncu yıldız 0'da borç sarmalında, nedenini anlamıyor.

| # | Mekanik | Sorun | Emek | İlham |
|---|---|---|---|---|
| 1 | ✅ **"Yıldız neden düştü" raporu + toparlanma:** gün raporu kayıp nedenlerini sıralar; yıldız düşükken hatasız teslim daha çok yıldız kazandırır | 3 | Küçük | — |
| 2 | ✅ **Robot yıpranması ve bakım:** güvenilirlik her gün düşer, arıza işi durdurur; bakımı "tamirci" çalışan ya da para yapar | 1, 2 | Orta | [OpenTTD servis](https://wiki.openttd.org/en/Manual/Servicing) |
| 3 | ✅ **Robotun yapamadığı siparişler:** kırılgan/değerli/VIP siparişi yalnız usta çalışan yapar, ödemesi yüksek | 2 | Küçük | — |
| 4 | ✅ **Haftalık iki seçenekli yükseltme** | 1 | Küçük | Mini Motorways |
| 5 | ✅ **Ar-Ge ağacı, katlanan maliyet** (hız, kapasite, yeni robot) | 1 | Büyük | [Automation forum](https://discourse.automationgame.com/t/common-problem-of-nearly-all-business-tycoon-games/2919) |
| 6 | Çalışan eğitim yuvaları (hızlı toplama, hasarsız paket, tamir) | 1, 2 | Orta | Two Point Hospital |
| 7 | Dalga toplama: siparişler kamyon saatine göre dalga halinde salınır | 1 | Orta | depo pratiği |
| 8 | Sayım ve fire: stok sapar, sayımı çalışan yapar | 1, 2, 3 | Orta | depo pratiği |
| 9 | İade hattı: satılabilir / onarılır / hurda ayırma | 2, 3 | Orta | depo pratiği |
| 10 | ABC yerleşimi: hızlı satanlar öne, talep değişince yeniden yerleştirme | 1, 2 | Orta | MIT çalışması (yukarıda) |
| 11 | Yönetim kurulu: 10 günde bir büyüme hedefi, prim ya da kısıt | 1 | Orta | aynı forum |
| 12 | Cross-docking: gelen mal rafa girmeden bekleyen siparişe | 1 | Küçük | depo pratiği |

Önerilen sıra: 1 → 3 → 2 → 4 (kasa yine birikirse 5).

