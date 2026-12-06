# Beyin: Kargola

Kargola'nın kısa hafızası: ne yapıldı, nasıl yapıldı, nelere dikkat edilecek. Her büyük işten sonra
güncellenir. Ayrıntılı yapı ve kullanım README'de; güncel iş sırası `docs/inceleme_ve_plan.md`'de;
Excel maddelerinin uzun günlüğü `docs/oyun_yapilacaklar_plani.md`'de.

## 1. Proje
- İzometrik 3D depo/kargo yönetim oyunu. Godot 4.7.2 + GDScript, Türkçe arayüz, yorum ve commit mesajı.
- Erken Erişim; son yayımlanan sürüm 0.4.0 (`project.godot` → `config/version`).
- Godot: `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe`
  (`$env:GODOT` olarak ver).

## 2. Mimari kuralı
- Oyun mantığı `src/core` içinde, sahnesiz ve test edilebilir. `src/game` (sahne) ve `src/ui` (arayüz)
  yalnızca `GameState`'i çağırır ve `events` kuyruğunu okuyup gösterir.
- Aynı tohum aynı günü üretir (`rng`); hedefler ve kampanyalar rastgelelik kullanmaz.
- Bütün denge sayıları `data/game_data.json` → `balance`; ürünler, firmalar, otomasyon, bölgeler de orada.
  Dosyada karışık satır sonu var (CRLF ve LF) — düzenlerken satırın kendi sonunu koru.

## 3. Önemli sistemler (nerede)
- Sipariş akışı: `GameState` (sipariş → toplama → paketleme → bant → rampa → kamyon/kurye → kasa).
- Oyuncunun turu: `active_order_id` + `batch` (aynı turda en çok `batch_max_orders` = 3 sipariş, ortak sepet).
  Sepetin siparişlere payı `cart_share()`; paketlenince sıradaki etkin olur. Panelde "+ Tura ekle" / "Turdan çıkar".
- Otomasyon (`automation.gd`): bant makinesi → etiket otomatı → toplayıcı robot → paketleme robotu → şarj
  istasyonu, sıralı satın alma. Makineler elle paketlemede adımları yapar ama süreyi atlatmaz:
  paket `packing_minutes(order)` kadar sürer, etiket otomatı süre dolunca banda verir.
- Özel siparişler (kırılgan/VIP): `Order.special`; seviye 5'ten itibaren ≈%18, türü sipariş numarasından türetilir
  (`OrderGenerator.special_kind`, rng akışı değişmez). Robotlar almaz; çalışan ustalık ≥ `special_min_mastery`
  ise alır; prim `Delivery.special_bonus` (%30).
- Haftalık yükseltmeler: `upgrades.gd` (`Upgrades`), veri `upgrades` listesi. 7 günde bir iki teklif (gün +
  oyun tohumundan, rng kullanmaz); biri alınır, teklif sonraki teklif gününe kadar geçerli, her sabah yeniden
  sorulur (`src/ui/upgrade_dialog.gd`). Fiyat = taban × 1,6^kademe × (1 + 0,25 × (seviye−1)). Etkiler:
  `unit_cost`, kutu maliyeti, bahşiş, sipariş aralığı, robot süreleri, çalışan hızı.
- Ürün çıkarma: `product_launch.gd` (`ProductLaunch`), veride `"launch": true` ürünler katalogda yok
  (`GameData.products_unlocked_at` atlar). Satılabilir liste her yerde `GameState.available_products()`
  (katalog + satıştaki ürünler). `launches[pid]` aşamaları sample → tested → live; talep kademesi tohumdan.
  Sipariş üretimi `generate(..., product_list, weights)`; sipariş aralığı `/ (1 + ProductLaunch.traffic)`.
- Ar-Ge: `research.gd` (`Research`), veri `research` listesi (branch, level, price, days, requires, stat, effect).
  Tek araştırma (`research_active`, `research_days_left`), bitince `research_done`; gün başında
  `Research.on_day_start`. Etkiler `Research.factor/effect(gs, stat)`: robot_wear, repair_cost, robot_time,
  packing_time, rent, salary (gün sonunda toplam maaşa), special_bonus, star_loss, payout (`_deliver`).
- Robot bakımı: `Automation.condition/slowdown/is_broken/repair` (`GameState.robot_condition`, picker/packer).
  İş başına `robot_wear_per_job` yıpranma, `robot_slow_below` altında yavaşlama, 0'da arıza. Onarım parayla
  (`repair_cost`, gün raporunda "maintenance") ya da `WorkerSystem.TECHNICIAN` rolüyle (iş tipi technician).
- Çalışanlar: `worker_system.gd`. Usta çalışan hızlanır (`mastery_speed_bonus`), maaşı ustalık başına
  `mastery_salary_bonus` artar. Robot rotası: `WarehouseGrid.find_path` (AStarGrid2D).
- Memnuniyet/bahşiş: `reputation.gd` (gün raporunun "Memnuniyet" bölümü `Reputation.day_summary`; yıldız
  değişimi `GameState.record_star` — `star_recovery_below` altında zamanında teslim `star_recovery_mult` kat); günlük hedefler: `daily_goals.gd`; borç faizi ve tedarikçi
  desteği (`rescue_if_stuck`): `GameState`.
- Raflar: 17 temel yer + 2 satın alınabilir bölge (toplam 27, `RACK_SLOTS`). "Boşalt" stoğu mal kabule
  taşır ama açık siparişlerin adetlerini rafta bırakır. Rafı olmayan ürünün mal kabuldeki adedi satılabilir
  stok sayılmaz (müşteri o ürünü sipariş etmez).
- Mal kabul arka (kuzey) duvarda (13–14, 0), ayırıcının batısında; tedarik kapısı kuzey duvarda
  (`building._doors` anahtarı "x,0,N"). Tedarik kamyonu `main._drive_supply_truck`: kamyon sahasından kuzeye,
  `Building.SUPPLY_LANE_Z` şeridinde batıya, kapıya geri geri. Eski kayıtlarda `ensure_receiving_placement()`
  taşır; yer doluysa rampa yerlerine basmayan en yakın boş yere koyar (o zaman eski doğu kapısı kullanılır).
  Ayırıcı 2x12, (15,0)'dan başlar (eski kayıtta (15,3) ise `WarehouseGrid.from_dict` kuzeye taşır).
- Kargo firmaları anlaşmayla açılır (seviyeyle değil): `GameState.contracts`, `sign_contract` (veri
  `contract_cost` + `min_stars`: Martı 0, Çınar 2.000/3★, Şimşek 6.000/4★). Kendi kargomuz (`"own": true`,
  kimlik "kargola") `found_own_carrier(ad)` ile 8.000 ₺; ad `own_carrier_name`, `rename_own_carrier` ücretsiz.
  Ekranda firma adı HER ZAMAN `state.carrier_name(cid)` ile yazılır (veri adı değil). Sipariş üretici
  `unlocked_carriers()` listesini alır. Eski kayıt: `SaveGame.LEGACY_CARRIER_LEVELS` (1/2/3/5) ile seviyesine
  göre anlaşmalı sayılır. Arayüz `src/ui/carrier_panel.gd` (Depo yönetimi → Kargo firmaları).
- Dış çevre (`building.gd`): yalnızca salon ve açık bölgelerin altı beton (`_build_lots`); kilitli genişleme
  alanı çitli çimen arsa + "GENİŞLEME ALANI" tabelası; satın alınınca `rebuild()` betonlar. Zemin
  (`main._rebuild_floor`) de yalnızca açık bölgeleri döşer. Yol güneyde z 23.4–26.4 (`Building.ROAD`).
- Kayıt: `save_game.gd` (şema doğrulama + eski kayıt göçleri); diske yazma `src/game/save_io.gd`
  (geçici dosya → doğrula → yedekle → taşı; bozuk asıl kayıt sağlam yedeği ezmez). Yeni alan eklerken: yaz, oku, eski kayıtta
  varsayılan ver, `_validate`'e bak, `test_save.gd`'ye göç testi ekle.

## 4. Araçlar
- Testler: `./tools/run_tests.ps1` (yeni test: `tests/test_<konu>.gd`, `extends TestCase`);
  `-Scene` sahne denetimlerini de çalıştırır. Çıktıda `SCRIPT ERROR` varsa başarısız sayar (CI de).
  Dikkat: `_initialize` içinde `quit()`'ten önce hata olursa Godot kapanmaz, takılır.
- Gerçek sahne, başsız (oyuncu kaydına dokunmaz): `tools/verify_ui.gd`, `verify_save_flow.gd`,
  `verify_truck_load.gd`. Çıktıda `SCRIPT ERROR` sayısı 0 olmalı (çıkış kodu hatada da 0 olabiliyor).
- Denge simülatörü: `tools/balance_sim.gd -- [gün] [tohum...] [--sloppy[=oran]] [--ads[=plan]] [--workers=N] [--technician] [--no-upgrades] [--no-research] [--no-launch] [--csv yol]`.
  İyi bot (kusursuz oyuncu), `--sloppy=0.1` ortalama oyuncu, `--sloppy` (0.3) dikkatsiz; seviye günleri,
  kasa, borç, maaş/reklam, meşguliyet, hedef tutma oranı.
- Sürüm: `tools/build_release.ps1` (testler + Godot dışa aktarım + Inno Setup). Kurulum imzasız:
  kod imzalama sertifikası yok; signtool yalnızca electron-builder önbelleğinde. Seçenekler: Certum bulut
  sertifikası, Microsoft Store (MSIX), ya da itch/Steam'de imzasız.

## 5. Kararlar
- Yol bulma AStarGrid2D (NavigationServer değil): depo kare tabanlı.
- Otomasyon sıralı alınır; arayüz sırayı ve eksik ön koşulu gösterir.
- Makineli elle paketleme de süreli (makine her biri 1 dk kısaltır) — oyuncu, çalışan, robot aynı kural.
- Çoklu iş (#6) = bir turda 2–3 sipariş toplamak (kuyruk değil).
- Denge değerlerini simülatör ölçmeden değiştirme; değişince 15 ve 30 günlük ölçümü plana yaz.
- Ekonomi turu (30 gün, tohum 1–3): hedef tutma ölçütü "ortalama oyuncu" (`--sloppy=0.1`) ≈ %75;
  kusursuz bot ≈ %90+, dikkatsiz bot ≈ %10–20. Kira seviyeyle artar (`rent_today()` = `rent_per_day` +
  `rent_per_level` × (seviye−1)); "gecikmesiz" hedefinin adet şartı da seviyeyle artar (`goal_no_late_step`).

- Lisans: `docs/lisans_kaydi.md`. 7 modelin (Fab/Sketchfab kökenli görünen; kullanılmayan 2 model silindi) kaynağı ve lisansı bilinmiyor;
  depo herkese açık. Kullanıcı kaynağı bulana ya da CC0 karşılığıyla değiştirilene kadar açık risk.

## 6. Dikkat
- Kullanıcı değişiklikleri başka araçla da yapıyor: çalışma ağacında başkasının commit'lenmemiş işi olabilir.
  Kendi dokunmadığın dosyaları geri alma; commit'i kullanıcı onaylayınca yap, push'u ayrıca sor.
- Sahnede elle görülmemiş işler var (robot rotası, tünel, rampa kapasitesi, Raflar sekmesi, Boşalt, tur
  toplama): "test geçti" ≠ "oyunda doğru görünüyor".
- `RACK_SLOTS` gibi sabit diziler büyüyünce arayüzdeki sabit varsayımlara (sıra adları, sütun sayısı) bak.
