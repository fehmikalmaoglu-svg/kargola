# Kargola — değişiklik incelemesi ve sonraki plan (4 Aralık 2026)

`oyun_yapilacaklar (1).xlsx` içindeki 30 madde için yapılan son değişikliklerin (d1bc677, 709582e ve
commit'lenmemiş çalışma ağacı) incelemesi ve buna göre sıradaki iş planı. Ayrıntılı madde günlüğü
`docs/oyun_yapilacaklar_plani.md` içinde duruyor; bu dosya yalnızca güncel durumu ve sırayı verir.

## Doğrulananlar

- `tools/run_tests.ps1`: 131 test, 4.281 doğrulama geçti.
- `tools/verify_ui.gd`, `verify_save_flow.gd`, `verify_truck_load.gd` (gerçek sahne, başsız): akışlar
  bitiyor; tek çalışma anı hatası aşağıdaki B1.
- Raf yerleşimi: 17 temel + 2 ek bölgeyle 27 rafın hepsi alındığında da her nesnenin erişim karesine yol var.
- Denge (15 gün, tohum 1–3, iyi bot): seviye 5 → 7. gün, seviye 10'a ulaşılmıyor; geç teslim 0;
  hedefler Z %100 / K %97 / G %100; en düşük kasa −41…−101, 2 borçlu gün, tedarikçi desteği yok.
- İnceleme yöntemi: commit'lenmemiş fark satır satır okundu; iki commit yalnızca testler, sahne
  doğrulama betikleri ve simülatörle kontrol edildi (satır satır değil).

## Bulunan hatalar

| # | Önem | Yer | Sorun | Önerilen düzeltme |
|---|---|---|---|---|
| B1 | ✅ Düzeltildi (Yüksek) | `src/ui/rack_tab.gd:50` | Raf yerleri 27'ye çıktı ama sıra adları `["A","B","C"]` ve 4 sütun varsayıyor. 13. yerde `Out of bounds get index '3'` hatası; döngü yarıda kesildiği için özet, fiyat ve "Raf satın al" düğmesi güncellenmiyor. Depo yönetimi → Raflar sekmesi her açılışta bozuk. | Adı dizin yerine sıra/bölgeden üret (ör. `char(65 + i / 4)` ya da bölge adına göre) ve 27 yer için testi ekle. |
| B2 | ✅ Düzeltildi (Yüksek) | `src/core/game_state.gd:883` (`unload_shelf`) | Boşaltılan stok mal kabule gider; `free_stock()` mal kabulü de saydığı için müşteriler o ürünü sipariş etmeye devam eder. Raf başka ürüne atanınca o ürünün hiç rafı kalmaz: `waiting_for_stock` yalnız rafları saydığından siparişler sonsuza dek bekler → gecikme, yıldız düşüşü. Açık siparişlere ayrılmış adetler de boşaltılabiliyor. | `free_stock()` rafı olmayan ürünün mal kabul adedini saymasın (ya da sipariş üretimi rafı olan ürünlerle sınırlansın); boşaltmada açık siparişlere ayrılan adetleri rafta bırak ya da uyar. Test: boşalt → başka ürüne ata → o üründen yeni sipariş gelmemeli. |
| B3 | ✅ Düzeltildi (Orta) | `src/core/save_game.gd:379` | Eski kayıtta mal kabul her durumda (13,12)'ye taşınmaya çalışılıyor; `grid.move` başarısız olursa sessizce eski yerinde kalır. Eski yer (17,0) ise ardından Kargola rampası yerleştirilemez ve `ramp_objects`'ta o firma eksik kalır. | Taşıma sonucunu kontrol et; başarısızsa yakın boş yere yerleştir (ensure_staging gibi) ve rampa yerleşemezse firmayı kilitli say. Eski kayıt testi: (13,12) doluyken yükleme. |
| B4 | ✅ Düzeltildi (Orta) | Sahne (`main.gd` `_spawn_supply_truck`, `building.gd` `_doors`) | Mal kabul (13–14,12) güneyde, tedarik kapısı ise doğu duvarında y=12'de: kamyon kapıya, koliler 7 kare içeride beliriyor. Mantık doğru, görünüm kopuk. | Sahnede bak; gerekirse kapıyı/kamyonu mal kabule hizala ya da arada taşıma animasyonu göster. |
| B5 | ✅ Düzeltildi: süreli, makine kısaltır | `src/ui/packing_screen.gd:248`, `game_state.gd:803` | Elle paketlemede artık süre bekleniyor, ama bant makinesi + etiket otomatı alınınca kutu seçimi paketi anında gönderiyor (süre atlanıyor). Makineler çalışan/robotta yalnız 1'er dakika kazandırıyor; oyuncuda bütün bekleme kalkıyor. | Karar ver: makineli elle paketleme de `packing_minutes` kadar mı sürsün, yoksa anında mı? Seçilene göre iki yol tutarlı olsun. |
| B6 | ✅ Düzeltildi (Düşük) | `src/ui/stock_panel.gd:126` | "Öner" ipucu stok + yoldaki adedi gösteriyor, öneri hesabı ise serbest stok (siparişlere ayrılanlar düşülmüş) + yoldakini kullanıyor; sayılar uyuşmayabilir. | İpucunda da `free_stock` kullan. |
| B7 | ✅ Düzeltildi (Kozmetik) | `tools/balance_sim.gd:17` | Silinen sabitin yorumu kaldı. | Satırı sil. |

## Maddelerin durumu

**Kodlandı, test geçti, sahnede elle görülmesi gerekiyor:** #1 robot rotası, #2 robot süresi, #3 robot
sırası açıklaması, #7 araç kuyruğu, #8 üst bar/bildirim, #9 raf ürün ölçüsü, #10 rafa tıklama,
#11 depo genişletme (2 bölge), #12 şarj istasyonu, #13 paketleme yükseltmesi, #14 rampa kapasitesi,
#16 memnuniyet 0'dan, #17 çalışanlar, #18 yatırım kalemi, #19 fiyatlama, #20 kendi kargomuz,
#21 kampanyalar, #22–24 sipariş paneli ve çoklu tıklama, #25 modeller (3 ürün), #26 ışık, #27–28 dönüş/tünel.

**#4 raf yetmiyor:** B1 (Raflar sekmesi) ve B2 (Boşalt) düzeltildi; sahnede elle görülmesi gerekiyor.

**Kısmen / açık:**
- #5–6 otomasyonda tıkanma ve çoklu iş: ✅ Bir turda 2–3 sipariş toplama eklendi ("+ Tura ekle",
  ortak sepet, sırayla paketleme, kayıtta korunur; `tests/test_batch.gd`). Sahnede elle görülmesi gerekiyor.
- #15 ekonomi: ✅ 30 günlük ekonomi turu yapıldı (aşağıda "Ekonomi turu ölçümü"). Açık kalan: geç oyunda
  para harcanacak yer azlığı ve robotlardan sonra oyuncunun boşta kalması (içerik işi).
- #29 pazarlama/reklam/ürün çıkarma: reklam planları var; ✅ ürün çıkarma eklendi (aşağıda).
- #30 genel oyun testi: otomatik kısmı tamam; baştan sona elle oynanış yapılmadı.

## Sıradaki plan

1. **Hataları kapat (önce):** B1, B2 ve B7 düzeltildi (134 test geçiyor, `verify_ui` hatasız). B3 de düzeltildi (135 test). B6 de düzeltildi. Ardından testler + `verify_ui` hatasız çalışmalı.
2. **Commit'le:** şu an çalışma ağacında 20 değişmiş, 6 yeni dosya var. Hatalar düzelince tek ya da
   iki anlamlı commit (ör. "raf boşaltma, paketleme süresi, mal kabul taşıma" + "düzeltmeler").
3. **Elle sahne turu (#30):** yeni oyundan başla; sırayla kontrol et: robot rotası ve şarj, rafa tıklama,
   çoklu tıklama, panel kapalıyken hazırlama, elle paketleme süre çubuğu, tedarik kamyonu ve mal kabul
   (B4), dönüş/tünel, rampa kapasitesi, Raflar sekmesi, Boşalt → yeniden ata, bölge satın alma, dar pencere.
   Bulunanları Excel'e "Not" sütunuyla yaz; geçenleri "Bitti" yap.
4. **Tasarım kararları:** ✅ B5 süreli (makine kısaltır), #6 bir turda 2–3 sipariş — ikisi de uygulandı (143 test).
5. **Ekonomi turu (#15, #21, #29):** ✅ Yapıldı (146 test). Simülatöre `--ads`, `--workers`, maaş/reklam
   giderleri, meşguliyet ve kampanya notu eklendi; hedefler ve kira ayarlandı (aşağıda).
5b. **Araştırma belgelerinden (`arastirma_acik_kaynak.md`):** ✅ kayıt atomik yazılıyor; ✅ test koşucusu ve
   CI `SCRIPT ERROR` görünce başarısız. Açık: model lisansları (`lisans_kaydi.md`, kullanıcı kaynağı bulmalı),
   ✅ kullanılmayan `lowpoly_objects_pack.glb` ve `phone/` silindi.
6. **Kalan içerik:** ✅ #29 ürün çıkarma, #25 diğer ürün modelleri, ✅ 0.5.0 kurulumu, ✅ 0.6.0 kurulumu (sözleşmeler, ikinci robot, 3. tur modeller), ✅ 0.7.0 kurulumu (yatırımlar, vergi, prestij)
   (imza için sertifika kararı ayrı).

## Ekonomi turu ölçümü (30 gün, tohum 1 2 3)

Değişen değerler: `goal_on_time_base` 6→7, `goal_on_time_max` 14→16, `goal_income_base` 1200→1000,
`goal_income_step` 400→700, yeni `goal_no_late_step` 1 (gecikmesiz hedefin adet şartı seviyeyle artar,
üst sınır `goal_on_time_max`), yeni `rent_per_level` 50 (kira seviye 1'de 80, seviye 10'da 530 ₺).

| Profil | Hedef tutma Z / K / G | Sv5 günü | Sv10 günü | Son kasa | Borçlu gün |
|---|---|---|---|---|---|
| İyi (kusursuz) — önce | %98 / %97 / %100 | 7 | 24–25 | 64–75 bin | 2 |
| İyi (kusursuz) — sonra | %93 / %87 / %98 | 7–8 | 24–25 | 60–63 bin | 3 |
| Ortalama (`--sloppy=0.1`) — sonra | %88 / %77 / %65 (≈%77) | 9 | 28–30 | 17–40 bin | 11 |
| Dikkatsiz (`--sloppy`) — önce | %52 / %75 / %38 | 11–12 | — | 2–19 bin | 7 |
| Dikkatsiz (`--sloppy`) — sonra | %18 / %17 / %2 | 11–12 | — | ≈0 | 27 |
| İyi + `--ads=regional_ad` — sonra | %100 / %95 / %100 | 7–8 | 22–23 | 76–90 bin (reklam 16,5 bin) | 3 |
| İyi + `--workers=2` — sonra | %93 / %87 / %98 | 7–8 | 24–25 | 54–61 bin (maaş 7,5 bin) | 7 |

Bulgular:
- Hedefler artık "ortalama oyuncu"da ≈%75 tutuyor; kusursuz bot ≈%90+. Dikkatsiz bot (siparişlerin %30'unu
  bilerek geciktiren) yıldızı 0'da kalıp borç sınırında dolaşıyor — bilinçli bir ceza, ama oyun bu oyuncuya
  "neden" olduğunu açıkça göstermeli (gün raporunda gecikme → yıldız → sipariş azlığı bağı).
- Reklam: bölgesel reklam 16,5 bin harcamaya karşı kasayı ≈23 bin artırıyor (iyi yatırım); mahalle ilanı
  (12 bin harcama, ayardan önceki ölçüm) ≈+8 bin — zayıf ama artıda.
- Çalışanlar: robotlar alındıktan sonra iki çalışan yalnız maaş yiyor (−7,5 bin, ek teslim yok). Çalışanın
  robotlardan önce ya da robotlarla birlikte bir işe yaraması için tasarım kararı gerekiyor.
- Geç oyun: 12. günden sonra (paketleme robotu + şarj istasyonu) botun meşguliyeti %40'tan %5–12'ye düşüyor
  ve kasa 60 bine yığılıyor; harcanacak yer yok. İçerik önerisi: ek bölgeler/raf yükseltmeleri, kapasite
  yükseltmeleri, ürün çıkarma (#29) gibi yeni para yerleri.
- B9 ✅ Düzeltildi: ustalık artık maaşı düşürmüyor, ustalık başına `mastery_salary_bonus` (4 ₺) artırıyor
  (`tests/test_stock.gd`). 2 çalışanlı 30 günde toplam maaş 7,5 bin → 11,8 bin ₺; çalışanların robotlardan
  sonra işe yaramaması sorunu sürüyor.

## Yıldız raporu ve toparlanma (araştırma önerisi D-1)

- Gün raporuna "MEMNUNİYET" bölümü: gün başı → gün sonu yıldız, zamanında teslimin kazancı, gecikmelerin kaybı,
  en geç 3 sipariş (kod, kargo, kaç dakika geç) ve sonuç notu (sipariş akışı, bahşiş eşiği, ne yapmalı).
- Toparlanma: memnuniyet 1,5'in altındayken zamanında teslim 2 kat yıldız kazandırır (`star_recovery_below`,
  `star_recovery_mult`); üst bardaki memnuniyet ipucunda da yazar. Çevrimdışı ilerleme de aynı kuralı kullanır.
- Kayıt: `day_stats`'a `stars_start_c`, `star_gain_c`, `star_loss_c` (yüzde birim); eski kayıtta varsayılan verilir.
- 30 günlük ölçüm (tohum 1–3): ortalama oyuncu hedef %88/%80/%65, son kasa 41–52 bin (önce 17–40 bin), borçlu gün
  14; dikkatsiz oyuncu borçlu gün 27 → 19, hedef %23/%30/%5 (önce %18/%17/%2); iyi oyuncu %97/%93/%98.
- 155 test; sahnede gün raporu görüntüsüyle kontrol edildi.

## Özel siparişler (araştırma önerisi D-3)

- Seviye 5'ten itibaren siparişlerin ≈%18'i "Kırılgan" ya da "VIP" (`special_order_level`, `special_order_chance`).
  Tür sipariş numarasından türetilir; rastgele sayı akışı değişmediği için aynı tohum aynı siparişleri üretir.
- Toplayıcı ve paketleme robotu özel siparişi almaz; çalışan ancak ustalığı `special_min_mastery` (1) ise alır;
  oyuncu her zaman yapabilir. Bedeline `special_order_bonus` (%30) prim eklenir (gecikmede gecikme oranıyla).
- Sipariş panelinde turuncu "Kırılgan · +%30" / "VIP · +%30" etiketi ve ipucu; tutar primi içerir. Kayıtta `special`
  alanı; eski kayıtta normal sipariş.
- 30 günlük ölçüm: iyi oyuncuda geç oyun (13.–30. gün) meşguliyeti %5–12'den %7–21'e çıktı, ortalama %20 → %23;
  son kasa 59–67 bin → 72–73 bin (prim kasayı büyüttü: harcama yeri sorunu daha da belirgin). 2 çalışanla botun
  meşguliyeti %14 (özel siparişleri usta çalışan alıyor) ama kasa artmıyor; çalışanın değeri insan oyuncunun
  yükünü almasında. Ortalama oyuncu hedef %87/%87/%53; dikkatsiz borçlu gün 16.
- 160 test; sipariş paneli görüntüyle kontrol edildi.

## Haftalık yükseltmeler (araştırma önerisi D-4)

- 7 günde bir (gün 7, 14, 21, 28) iki yükseltme önerilir; biri satın alınır, teklif bir sonraki teklif gününe kadar
  geçerli, seçilmezse her sabah yeniden sorulur. Havuz (`upgrades` verisi): toptan alım (−%6 ürün maliyeti),
  kutu tedarikçisi (−%15 kutu), sadakat programı (+%3 bahşiş), sosyal medya ekibi (+%5 sipariş sıklığı),
  robot yazılımı (−%12 robot süresi), eğitim programı (+%6 çalışan hızı); kademe sınırı 3–4, seviye kilidi 3–6.
- Fiyat kademeyle ×1,6 ve seviyeyle (+%25/seviye) büyür; gün 7'de seviye 6'da 4–6 bin ₺.
- Teklif rng kullanmaz (gün + oyun tohumu): sipariş akışı değişmez, her oyun farklı teklif dizisi görür.
- 30 günlük ölçüm (iyi oyuncu): yükseltmeye 14–20 bin ₺ harcandı; son kasa 59–69 bin (yükseltmesiz 72–73 bin) —
  yükseltmeler maliyetlerini büyük ölçüde geri kazandırıyor ama kasa yine birikiyor. Ortalama oyuncu 13–15 bin
  harcadı; dikkatsiz oyuncu 0–10 bin. Hedef tutma değişmedi. Sonraki adım (gerekirse): Ar-Ge ağacı ya da
  robot bakımı ile sürekli gider.
- 167 test; yükseltme penceresi görüntüyle kontrol edildi.

## Robot bakımı (araştırma önerisi D-2)

- Toplayıcı ve paketleme robotunun durumu var (`robot_condition`, 0–1). Her iş %1,2 yıpratır; %50 altında
  işler yavaşlar (0'a yaklaşırken en çok 2 kat), 0'da robot arızalanır ve yeni iş almaz (elindekini bitirir).
- Onarım iki yolla: Otomasyon sekmesindeki "Bakım · X ₺" düğmesi (robot fiyatı × %25 × eksik durum, 50'ye
  yuvarlı) ya da yeni **Teknisyen** rolü: durumu %75 altındaki en yıpranmış robotu 45 oyun dakikasında
  tamamen onarır; onarım sırasında robot iş almaz. Gider gün raporunda "Robot bakımı" satırında.
- Kayıt `robot_condition` taşır; eski kayıtlarda robotlar 1,0 başlar.
- 30 günlük ölçüm (iyi bot, tohum 1–3): bakıma ≈4 bin ₺, arıza 0, son kasa 57–66 bin. `--technician` ile
  bakım 0, maaş ≈4,3 bin → teknisyen aşağı yukarı başa baş. Ortalama oyuncu kasası 34–44 bin. Kasa birikmesi
  azaldı ama bitmedi; sıradaki gider yeri Ar-Ge ağacı olabilir.
- 173 test (`tests/test_robot_maintenance.gd` 6 test); Otomasyon sekmesi yıpranmış/arızalı robotla görüntüyle
  kontrol edildi.

## Ar-Ge ağacı (geç oyun harcama yeri)

- Seviye 6'da Depo yönetimi → **Ar-Ge** sekmesi açılır. Üç dal, her dalda sırayla açılan üç kalıcı araştırma
  (veri `research`, kod `src/core/research.gd`, arayüz `src/ui/research_panel.gd`):
  - Otomasyon: Dayanıklı parçalar (−%40 yıpranma) → Öngörücü bakım (bakım yarı fiyat) → Akıllı robotlar (−%15 robot süresi).
  - Operasyon: Ergonomik paketleme (−%10 paketleme) → Yalın depo (−%20 kira) → Personel akademisi (−%15 maaş).
  - Müşteri: Özenli ambalaj (özel sipariş primi +%20) → Müşteri hizmetleri (−%30 yıldız kaybı) → Premium marka (+%5 ödeme).
- Bir anda tek araştırma; bedel başta ödenir (gün raporunda yatırım), araştırma 2–4 gün sonra bir sabah biter.
  Seviye kilidi 6–10, fiyat 6–20 bin, ağacın tamamı 99 bin ₺.
- 30 günlük ölçüm (tohum 1–3): iyi oyuncu Ar-Ge'ye 49 bin harcıyor, 5/9 araştırma bitiyor, son kasa 13–23 bin
  (Ar-Gesiz 57–66 bin). Ortalama oyuncu 28–37 bin harcıyor, son kasa 8–11 bin. Hedef tutma değişmedi
  (iyi 97/92/98, ortalama 87/87/53). Kalan araştırmalar 30. günden sonrasına harcama yeri bırakıyor.
- Etkiler küçük; Ar-Ge kendini 30 günde geri ödemiyor (bilinçli: kasa birikmesini emen kalıcı ilerleme).
- 180 test (`tests/test_research.gd` 7 test); Ar-Ge sekmesi görüntüyle kontrol edildi.

## Ürün çıkarma (#29)

- Seviye 5'te Depo yönetimi → **Yeni ürün** sekmesi. Katalog dışı altı ürün (veride `"launch": true`):
  Telefon Kılıfı, Ajanda, Termos (sv 5), Çizim Kalemi Seti, Yoga Matı (sv 6), Taşınabilir Şarj (sv 7).
- Akış: **numune** (1–2,5 bin ₺) → ertesi sabah talep belli olur (düşük ×0,5 / orta ×1 / yüksek ×1,6; oyunun
  tohumundan türetilir, rng kullanmaz) → **lansman** (3–7 bin ₺) → ürün sipariş havuzuna girer, ilk 3 gün talep
  ×1,5 → oyuncu raf atar ve tedarik verir → kartta satış adedi ve günlük ortalama → tutmazsa **tasfiye**
  (açık siparişte değilse; raf, mal kabul ve yoldaki stok maliyetin %50'sine satılır, yeniden lansman yapılabilir).
- Yeni müşteri: rafı olan her satıştaki ürün sipariş sıklığını talep × %10 artırır (`launch_traffic`). İlk
  denemede bu yoktu; ucuz yeni ürünler havuzu sulandırıp kazancı düşürüyordu (201 bin / 246 bin).
- 30 günlük ölçüm (tohum 1–3, iyi oyuncu): ürün çıkarmaya 29–31 bin ₺, 4 lansman; kazanç 260–287 bin
  (ürün çıkarmasız 241–251 bin), son kasa 22–25 bin (13–23 bin). Ortalama oyuncu 22–31 bin harcıyor, hedef
  tutma değişmedi (87/87/48–55). Simülatör bayrağı `--no-launch`.
- 187 test (`tests/test_product_launch.gd` 7 test); Yeni ürün sekmesi görüntüyle kontrol edildi (giriş metni
  taşıyordu, satır kaydırma eklendi; aynısı Ar-Ge sekmesine de).

## Arka tedarik kapısı, kargo anlaşmaları, dış çevre

- Bant boşluğu: ayırıcı 2x12'ye uzatıldı, (15,0)'dan başlar; kuzey şeritteki boşluk kapandı (eski kayıt göçü + test).
- Mal kabul arka (kuzey) duvara (13–14, 0) taşındı; tedarik kapısı orada. Tedarik kamyonu yoldan kamyon sahasına
  girer, binanın arkasına dolanır, "TEDARİK" park yerine geri geri yanaşır (B4 çözüldü). Eski kayıtlar taşınır.
- Kargo firmaları seviyeyle değil anlaşmayla: Martı baştan, Çınar 2.000 ₺ + 3★, Şimşek 6.000 ₺ + 4★. Kendi kargo
  firması 8.000 ₺ + oyuncunun verdiği ad (rampa tabelası, kamyon, etiket, sipariş paneli, raporlar); ad sonradan
  ücretsiz değişir. Yeni sekme: Depo yönetimi → Kargo firmaları. Eski kayıtta seviyesinde açık firmalar anlaşmalı sayılır.
- Dış çevre: zemin ve beton yalnızca açık bölgelerin altında; kilitli genişleme alanları çitli çimen arsa ve
  "GENİŞLEME ALANI" tabelasıyla görünür. Yol güneye alındı, arka asfalt avlu, sokak lambaları, çalılar.
- 30 günlük ölçüm (tohum 1–3, iyi oyuncu): bot Çınar'la 9–12., Şimşek'le ~22., kendi kargosunu 23–28. günde
  kuruyor; kazanç 244–273 bin (önce 260–287 bin), seviye 10 yine 24. gün, hedef tutma değişmedi. Son kasa
  7–26 bin (kendi kargosunu geç kuran tohumda düşük).
- 190 test; sahne denetimleri 0 SCRIPT ERROR; dış görünüm, tedarik kamyonu ve yeni sekme görüntüyle kontrol edildi.

## Ürün modelleri (#25)

- Kullanıcının indirdiği CC0 dosyalardan beş ürün gerçek modele geçti: Defter (Kenney Furniture Kit `books`),
  Masa Lambası (`lampSquareTable`), Yastık (`pillow`), Bluetooth Hoparlör (`speakerSmall`), Okul Çantası
  (Quaternius Backpack). Dosyalar `assets/kenney/furniture_kit/` ve `assets/models/cc0/`.
- Lisansı bilinmeyen `books_lowpoly.glb` silindi (bilinmeyen model sayısı 7 → 6). Lisanslar ekranına Kenney
  Furniture Kit ve Quaternius eklendi; `model-manifest.json` ve `lisans_kaydi.md` güncellendi.
- Kullanılmayanlar: "Kettle" dosyası bir demlik (su ısıtıcı değil), su ısıtıcı kodla çizimde kaldı; Drone
  modeli bir ürüne karşılık gelmiyor ve lisansı yazmıyor, projeye alınmadı.
- Kalan 13 ürün (şarj aleti, kalem seti, havlu, boya seti, su ısıtıcı, masa düzenleyici, akıllı saat ve
  yeni ürünler) kodla çizilmiş; uygun CC0 model bulunursa `ProductModels.MODELS`'e eklenir.
- 190 test (model testi beş yeni ürünün raf sınırını da denetliyor); raflar görüntüyle kontrol edildi.

## Sahne turu (#30) — otomatik kısım

Gerçek sahnede, pencereli çalıştırıp ekran görüntüleriyle bakıldı (6 Ara 2026):

- Bakıldı, sorun yok: paketleme yakın planı ve paneli, otomasyon sekmesi, gün sonu raporu, Esc menüsü,
  Boşalt → yeniden ata (stok mal kabule geçti, Stok sekmesinde "mal kabulde 10 · rafı yok"), iki bölge satın alma,
  toplayıcı robot ve şarj istasyonu (iş alıyor, pil düşüyor ve doluyor), 11:00 Martı alımında 2 teslim, tedarik
  kamyonunun arka kapıya yanaşması, 1280×720 pencerede üst bar ve Stok sekmesi.
- Düzeltilen 1: genişleme bölgesi satın alınınca dışarıdaki çit, "GENİŞLEME ALANI" tabelası ve dubalar bina
  içinde kalıyordu (`Building.rebuild` eski parçaları silinmeden `Props.bake` yeni ağa katıyordu).
- Düzeltilen 2: paketleme bitince kamera geri çekilirken "Paketleme" ve "Bekleme alanı" yazıları dev boyutta
  görünüyordu; yazılar artık kamera geri çekildikten sonra açılıyor.
- Düzeltilen 3 (araç): `tools/verify_ui.gd` profil ekranını kapatmadığı için ekran görüntüleri profil penceresi
  altında kalıyordu; artık oyunu başlatıp öyle çekiyor.
- Düzeltilen 4: toplayıcı robot açık zeminde çapraz gidiyordu (yol bulucu `AStarGrid2D` çapraza izin veriyor;
  insan için doğal, robot için tuhaf). Robotun görsel rotası `WarehouseGrid.orthogonal_route` ile yalnızca dik,
  az dönüşlü L parçalarına çevriliyor. Oyuncunun yürüyüşü ve iş süreleri değişmedi (191 test).
- Hâlâ elle bakılmalı (oyun hissi): çoklu tıklama kuyruğu, kamyonun tünelden çıkışı, ses dengesi, düşük kalite
  ayarında kare hızı, uzun oturumda (birkaç gün) akıcılık.

## Claude Design ürün modelleri (#25 devamı)

- Kullanıcı Claude Design ile 18 GLB üretti (low-poly, 84–432 üçgen, Three.js dışa aktarımı). Hepsi
  `assets/models/design/` altında ürün kimliğiyle: 13 kodla çizilen ürün (şarj aleti, akıllı saat, powerbank,
  telefon kılıfı, havlu, su ısıtıcı, termos, yoga matı, kalem seti, boya seti, masa düzenleyici, ajanda, çizim
  kalemi seti) + kupa ve kulaklık (eski lisansı bilinmeyen modellerin yerine) + depo süsleri yangın tüpü, koli
  yığını, el arabası.
- Kaynağı bilinmeyen `cafe_cup`, `headphones`, `fire_extinguisher`, `free_pack_boxes`, `hand_truck` dosyaları
  silindi; bilinmeyen lisanslı tek dosya `shelves_double/` (malzeme rafı) kaldı.
- Artık bütün ürünler model dosyasıyla görünüyor (kodla çizim yalnızca dosya yüklenemezse yedek). Model testi 20
  ürünün raf sınırına sığdığını denetliyor; raflar ve depo süsleri oyunda görüntüyle kontrol edildi (191 test).
- Kullanılmadı: "Low poly book by Anastasiia Ku" (lisansı belirtilmemiş).

## Bütün modeller projeye ait (#25 sonu)

- Kullanıcının isteği: oyundaki her varlık bize ait olsun, ileride yayınlanabilsin. Claude Design ile 22 model daha
  üretildi (promptlar `docs/claude_design_promptlari.md`): malzeme rafı, tarayıcı kapı, trafik konisi, 7 araba,
  ofis masası, sandalye, dolap, saksı, monitör, klavye, kahve makinesi, defter, masa lambası, yastık, hoparlör,
  sırt çantası. Hepsi `assets/models/design/` altında (toplam 40 GLB, 96–752 üçgen).
- `Props.kenney` ve `Props.furniture` yerine `Props.design(ad, boyut, dönüş)`; arabalar 180° çevrildi (yeni
  modellerin önü -z). `assets/kenney/`, `assets/models/cc0/`, `assets/models/shelves_double/` ve
  `tools/inspect_kenney.gd` silindi. Üçüncü taraf olarak yalnızca Rubik yazı tipi (OFL) ve Godot (MIT) kaldı.
- El arabası ve ikinci yangın tüpü tarayıcı kapının içine giriyordu; batı duvarına, varillerin yanına taşındı.
- Lisans: `assets/LICENSE-ASSETS.md` (tüm hakları saklıdır); Lisanslar ekranı buna göre güncellendi.
- Aynı 22 modelin dokulu sürümü geldi (geometri aynı; gömülü PNG, en çok 512 px, dokulu her parçada UV var) ve
  düz renkli sürümlerin yerine geçti: cam yansıması, ekran arayüzü, ahşap ve kumaş dokusu.
- Otopark, ofis, tarayıcı kapı, malzeme rafı ve koniler oyunda görüntüyle kontrol edildi; 191 test geçti.

## Kodla çizilen nesneler modele döndü (2. tur)

- 25 model (`docs/claude_design_promptlari_2.md`): kamyon, depo rafı, paketleme masası, toplayıcı ve paketleme
  robotu, palet, çalışan (erkek/kadın), konveyör modülü ve ucu, ayırıcı kızağı ve kolu, bantlama/bant/etiket
  makineleri, el arabası, koli, şarj istasyonu, tavan ve direk lambası, iki ağaç, çalı, varil, soyunma dolabı.
- Her `Props` işlevi önce modeli dener, dosya yoksa eski kod çizimine düşer. Yeni yardımcılar: `design_raw`,
  `design_fixed`, `tint` (firma_rengi, yelek, kask, varil; aynı renk paylaşılır), `set_mat` (ampul gece yanar),
  `repivot` (kapı/uzuv/kol menteşesi parça kutusundan; dosyada pivotlar orijindeydi). `bake` artık yüzey
  boyamalarını (`get_active_material`) da birleştiriyor.
- Kamyon 180° çevrilip arka ağzı eski kapı hattına (z −2,05) oturtuldu; kapılar 265° açılıyor, yükleme aracı
  5/5 paket. Konveyör 1 m modüllerle kuruluyor, kavşak ağzında o yanın korkuluğu kaldırılıyor.
- Ölçüm (1280×720, varsayılan görünüm): çizim çağrısı 2335 → 2010, kare süresi aynı (~4,2 ms).
- 191 test, üç doğrulama aracı 0 SCRIPT ERROR; masa, raflar, ayırıcı, kamyon, batı duvarı ve yol görüntüyle
  kontrol edildi.

## Son kod çizimleri modele döndü (3. tur)

- 6 model (`docs/claude_design_promptlari_3.md`): yol tüneli, çöp konteyneri, rampa tamponu, su sebili, tel çit
  ve alçak ahşap çit. Dosya yoksa her biri eski kod çizimine düşer.
- Tünel yolun iki ucunda, ağzı yola bakacak şekilde ±90° çevrilir; içindeki `ampul` bantları gece yanar.
  Konteynerlerin `govde` malzemesi yeşil/laciverte boyanır; tamponlar tedarik ve kamyon kapılarının iki yanında.
- Çitler `Building._fence_run` ile kurulur: 2 m'lik modüller uç uca dizilir, kenar uzunluğuna göre z'de hafifçe
  esnetilir, sonda tek direk eklenir. Tel çit kamyon sahasının doğusunda (örgü alfa maskeli), ahşap çit kilitli
  genişleme arsalarının dört kenarında. Arsa tabelası ve dubalar `_lot_sign`'a, ağaç/çalı/sokak lambası
  `_build_trees`'e ayrıldı.
- Kalan kod çizimleri bilinçli: duvarlar, zemin ve çizgiler, yazılı tabelalar, paketleme ekranındaki koli.
- 191 test, üç doğrulama aracı 0 SCRIPT ERROR; tünel, kapı tamponları, tel çit, arsalar, ofis ve konteyner
  görüntüyle kontrol edildi.

## Kurumsal sözleşmeler (geç oyun, #15 devamı)

Sorun: iyi oyuncu seviye 10'a 23.–24. günde ulaşıyor, sonra açılacak bir şey kalmıyor; oyuncu günün ≈%25'inde
meşgul, robotlar alındıktan sonra çalışanların işi yok.

- Seviye 8'de Depo yönetimi → **Sözleşmeler** sekmesi (`src/core/corporate.gd`, `src/ui/corporate_panel.gd`).
  3 günde bir (ya da açık teklif yokken ertesi sabah) iki teklif: biri normal, biri daha büyük ve bir gün uzun.
  Teklif rng kullanmaz (gün + oyun tohumu); ürün, satışta ve rafı olan ürünlerden seçilir.
- Kabulde teminat (ödülün %30'u) yatırım olarak ödenir. Sözleşme siparişleri (`S-gün-sıra`, tür `corporate`,
  etiket "Kurumsal · +%30") süre boyunca eşit aralıkla gelir, yalnız sözleşme ürününden oluşur. Robotlar işlemez;
  oyuncu ya da ustalığı ≥1 çalışan hazırlar — geç oyunda oyuncuya ve çalışanlara iş.
- Hepsi en çok `deal_allowed_late` (1) gecikmeyle teslim edilince ödül + teminat ("Sözleşme ödülü" satırı),
  +1 itibar puanı, 60 XP. Fazla gecikme ya da bitiş gününe kadar stok yetmeyip siparişlerin açılamaması:
  teminat yanar, itibar −1, memnuniyet −0,3; açık kalan kurumsal siparişler sıradan siparişe döner.
- İtibar kademeleri (0/2/5/9/14 puan): Yeni tedarikçi → Güvenilir → Tercih edilen → Stratejik ortak → Kurumsal
  lider. Kademe başına +2 sipariş, ödül +%25, iki kademede bir +1 gün.
- Kayıt: `deal_offer`, `deal_offer_day`, `deal`, `deal_points`, `deals_done`, `deals_failed`; eski kayıtta yok,
  bozuk ya da bilinmeyen ürünlü sözleşme atılır.
- 60 günlük ölçüm (tohum 1–2): iyi oyuncu 15–16 sözleşme, 0–1 bozulma, kademeler 19–23 / 25–29 / 37–41 /
  52–56. günlerde; ortalama oyuncu (`--sloppy=0.1`) 13–14 tamam, 3–5 bozulma, 60. günde en üst kademeye
  ulaşamıyor. Meşguliyet %26 → %29. Ödül sipariş başına 700 ₺ ile kasa 60. günde 500 bine çıkıyordu; 300 ₺'ye
  indirildi.
- O sırada açık kalan (çözümü: "Geç oyun harcama yerleri"): kasa birikmesi sözleşmelerden bağımsız sürüyor (sözleşmesiz de 60. günde ≈250 bin). Geç oyuna
  sürekli bir gider ya da büyük harcama yeri gerekiyor.
- 198 test (`tests/test_corporate.gd` 7 test); Sözleşmeler sekmesi ve kurumsal sipariş etiketi görüntüyle kontrol edildi.

## İkinci toplayıcı robot (#3)

- Otomasyona altıncı adım: **İkinci toplayıcı robot** (`picker_robot_2`, 6.500 ₺, şarj istasyonundan sonra,
  seviye 7). Otomasyon adımlarına isteğe bağlı `level` kilidi eklendi; kart "SEVİYE 7" ile kilitli görünür.
- Robot durumu anahtarla tutuluyor: `picker`, `picker2`, `packer` (`Automation.ROBOT_KEYS`). İki toplayıcı
  sırayla iş alır; ikinci robot ilk robot meşgulken bekleyen başka siparişleri (en çok 2'li tur) ya da mal
  kabuldeki kolileri alır. Her robotun enerjisi, yıpranması, bakımı ve teknisyen onarımı ayrı.
- Sahne: ikinci robot boştayken bekleme alanının yanında durur; işe çıkış/dönüş sıçramaları kısa yürüyüşle
  yumuşatıldı. Otomasyon sekmesinde iş durumu, enerji satırı ("Toplayıcı 2") ve bakım düğmesi var.
- Kayıt: eski kayıtta `picker2` alanları yok; boş iş, %100 enerji ve durumla açılır.
- 60 günlük ölçüm (tohum 1–2): bot robotu 23.–27. günde alıyor. İyi oyuncuda teslim ve kasa neredeyse aynı
  (sipariş akışı sınırlıyor, toplama hızı değil); ortalama oyuncuda kendi meşguliyeti %45 → %39, bozulan
  sözleşme 3–5 → 2–3. Değeri yoğun günlerde (kampanya, sözleşme) bekleme kuyruğunu eritmesi.
- 201 test (`tests/test_second_picker.gd` 3 test); Otomasyon sekmesi, bekleme alanında iki robot ve aynı anda
  iki robotun toplaması görüntüyle kontrol edildi.

## Geç oyun harcama yerleri: yatırımlar, vergi, prestij

Sorun: seviye 10'dan sonra alınacak bir şey kalmıyor, kasa 60. günde sözleşmelerle ≈410 bine çıkıyordu.

- Yeni **Yatırımlar** sekmesi (`src/core/investments.gd`, `src/ui/investments_panel.gd`, veri `investments`).
  Her öğe bir kez alınır, bedeli gün raporunda "Yatırım" satırına yazılır.
- Büyük yatırımlar (seviye 10): güneş santrali 45.000 (kira −%35), filo yazılımı 60.000 (robot süresi −%15),
  WMS 90.000 (paketleme −%12), ulusal marka 120.000 (ödeme +%6). Etkiler Ar-Ge'nin türleriyle toplanır
  (`Research.effect`).
- Prestij (oyun etkisi yok, `Building._build_prestige` çizer): yeşil depo 12.000, dinlenme köşesi 18.000 (sv 8),
  peyzaj 25.000, ışıklandırma 30.000 (sv 9), altın tabela 40.000 (sv 10). Süsler salonun dışında: içerisi raflara
  ve robot yollarına ayrılmış. Güney duvarındaki saksılar, bölge açılınca o hücrelerden kalkar.
- Giderler (`Investments.close_day`): teslim başına 12 ₺ işletme gideri; seviye 6'dan itibaren günlük kârın
  3.000 ₺ üstünden %20 kurumlar vergisi. Yatırımlar kârdan düşülmez. Gün raporunda ayrı satırlar; vergi kuralı
  Yatırımlar sekmesinde yazar.
- Ulusal TV reklamı (30.000 ₺, 7 gün, seviye 10): reklam planlarına isteğe bağlı `level` kilidi eklendi.
- Düzeltme: gün raporundaki net, sözleşme ödülünü saymıyordu.
- Kayıt: `investments` listesi; eski kayıtta boş, bilinmeyen ya da tekrar eden kimlik atılır.
- 60 günlük ölçüm (tohum 1–2): iyi oyuncunun kasası 300 / 219 bin (`--no-invest`) → 72 / 57 bin; alınan 7 ve 6 / 9,
  yani 60. günde hâlâ hedef var. Ortalama oyuncu (`--sloppy=0.1`) 35 bin, yalnız beş prestij alımı. Vergi toplamı
  61–96 bin, işletme gideri 15–17 bin. Seviye 10 günü değişmedi (22–23). Bot ucuzdan başlar; oyuncu önce yatırımı
  seçebilir.
- 208 test (`tests/test_investments.gd` 7 test); sekme, süsler (gündüz/akşam) ve altın tabela görüntüyle kontrol edildi.
