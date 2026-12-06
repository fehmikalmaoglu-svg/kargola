# Claude Design model promptları — 3. tur (son kod çizimleri)

Oyun içi analizde (6 Ara 2026) kodla çizilen ve modele dönünce belirgin iyileşecek 6 nesne kaldı. Ölçüler
oyundaki kodla aynıdır. Teslim: GLB, gömülü PNG doku (en çok 512 px), dosyalar
`C:\Users\fehmi\Desktop\asset\tur3` klasörüne tablodaki adla.

## Her prompta eklenecek ortak kurallar

```
Kargola adlı depo-yönetim oyunu için low-poly, hafif stilize 3B model üret.
Çıktı: tek GLB. Y yukarı, birim metre. Modelin tabanının ortası (0,0,0) noktasında, ön yüzü -Z
yönüne baksın. Dokular GLB içine gömülü PNG olsun (en çok 512 px); dokulu her parçada UV olsun.
Her parçaya anlamlı adlı ayrı malzeme ver. Logo, marka, yazı yok. İzometrik kameradan 8–30 m
uzaktan bakılacak: silüet net, renkler canlı ama yumuşak. Gizli iç yüzey üretme.
Ölçülere birebir uy.
```

Palet: koyu metal `#4A5059`, beton `#9A9690`, asfalt `#3E444C`, uyarı sarısı `#F2C230`, ikaz siyahı
`#22252A`, koyu yeşil `#2E3A33`, koyu lacivert `#22303F`, ahşap `#C9B48A`, koyu ahşap `#B59E72`,
beyaz `#ECECEC`, su mavisi `#8FC6F0`.

| Öncelik | Dosya | Nesne |
|---|---|---|
| 1 | `kargola_tunel.glb` | Yol tüneli girişi |
| 2 | `kargola_cop_konteyneri.glb` | Çöp konteyneri |
| 2 | `kargola_rampa_tamponu.glb` | Kamyon kapısı tampon direği |
| 3 | `kargola_su_sebili.glb` | Ofis su sebili (dolabıyla) |
| 3 | `kargola_tel_cit.glb` | Tel çit, 2 m modül |
| 3 | `kargola_ahsap_cit.glb` | Alçak ahşap çit, 2 m modül |

---

### 1. Yol tüneli — `kargola_tunel.glb`

Arabaların ve kamyonların haritadan girip çıktığı yol tüneli. **Uzunluk 8 m (Z ekseni boyunca), dış
genişlik 3,6 m, yükseklik 3,1 m.** Giriş ağzı **-Z** ucunda (yola bakan yüz); arka uç arazinin içine
gömülü sayılır, kapalı ve koyu olabilir.

| Parça | Ölçü / konum (m) | Renk | Not |
|---|---|---|---|
| İç boşluk | genişlik 3,1, yükseklik 2,8 | iç duvar koyu beton `#343A42`, derinlere doğru kararan | İçeri bakınca karanlık görünsün |
| Yan duvarlar | 0,16 kalınlık, 8 m boy, 2,8 yükseklik | beton dokusu `#9A9690` dışta | |
| Tavan | 3,4 × 0,2 × 8 | beton | Üstü toprak/çim kaplı olabilir (`#3F7D3A`) |
| Giriş portalı | ağızda çerçeve: iki ayak 0,28×2,9×0,28, üst kiriş 3,4×0,28×0,28 | koyu metal `#4A5059` | |
| Portal kaplaması | ağzın çevresinde taş/beton yüz, 0,3 kalınlık, üstte hafif çıkıntı | beton | |
| Ağız üstü ikaz şeridi | 3,1 m genişlik, 0,15 yükseklik | sarı–siyah çapraz şerit | |
| Tavan lambaları | içeride 3 adet küçük ışık bandı | `#FFE7B8` | Malzeme adı **`ampul`** (gece yanar) |
| Taban | asfalt devamı 3,3 × 8 | asfalt `#3E444C`, ortada kesik beyaz çizgi | |

### 2. Çöp konteyneri — `kargola_cop_konteyneri.glb`

Tekerlekli büyük endüstriyel çöp konteyneri. **1,4 × 1,1 × 0,9 m** (G×Y×D).

| Parça | Ölçü (m) | Renk | Not |
|---|---|---|---|
| Gövde | 1,4×1,0×0,9, üste doğru hafif genişleyen | malzeme adı **`govde`**, beyaz (oyun yeşil/lacivert boyar) | Kenarlarda takviye nervürleri |
| Kapak | iki parçalı menteşeli üst kapak, 1,45×0,06×0,95 | koyu kauçuk `#1E2024` | Biri hafif aralık olabilir |
| Yan kollar | iki yanda kaldırma kolu | koyu metal | |
| Tekerlekler | 4 küçük teker, çap 0,14 | koyu | |
| Ön | geri dönüşüm simgesi yok; yalnızca yatay şerit | beyaz şerit `#ECECEC` | |

### 3. Rampa tamponu — `kargola_rampa_tamponu.glb`

Kamyon kapılarının iki yanına dikilen çarpma koruma direği. **0,32 × 1,05 × 0,32 m.**

| Parça | Ölçü (m) | Renk | Not |
|---|---|---|---|
| Direk gövdesi | silindir ø0,28 × 1,0 (ya da köşeleri pahlı kare 0,3) | sarı `#F2C230` | Hafif çizik/yıpranma dokusu |
| İkaz bantları | 2 adet, 0,1 yükseklik, 0,35 ve 0,7 m'de | siyah `#22252A` | |
| Tepe kapağı | yarım küre ya da düz kapak, 0,31 çap | siyah | |
| Taban plakası | 0,32×0,03×0,32, dört cıvata | koyu metal | |
| Kauçuk tampon | kapı tarafına bakan yüzde (-Z) dikey kauçuk blok 0,12×0,6×0,08 | `#1E2024` | |

### 4. Su sebili — `kargola_su_sebili.glb`

Ofis köşesindeki damacanalı su sebili. **0,34 × 1,32 × 0,34 m** (damacana dahil).

| Parça | Ölçü (m) | Renk | Not |
|---|---|---|---|
| Gövde | 0,32×0,9×0,32, köşeleri yuvarlatılmış | beyaz `#ECECEC` | |
| Ön panel | iki musluk (mavi ve kırmızı uçlu), altında damlalık ızgarası | gri, musluklar `#2F6FD6` / `#D64545` | Önü -Z |
| Bardak tutucu | yanda karton bardak tüpü | beyaz | |
| Damacana | ø0,28 × 0,42, ters duran, boyunlu | yarı saydam görünümlü su mavisi `#8FC6F0` | |

### 5. Tel çit — `kargola_tel_cit.glb`

Kamyon sahasını çevreleyen tel çit, **2,0 m'lik modül**: oyun bunları **Z ekseni boyunca uç uca** dizer
(bu modelde çit X'e değil **Z'ye** uzanır). Yükseklik **1,3 m**.

| Parça | Ölçü (m) | Renk | Not |
|---|---|---|---|
| Direk | 1 adet, modülün **-Z ucunda**, 0,06×1,3×0,06 | koyu metal `#4A5059` | Diğer uçtaki direği bir sonraki modül verir |
| Tel örgü panel | 2,0 boy × 1,1 yükseklik, 0,1–1,2 m arası | gri tel, **saydam dokulu** (örgü deseni alfa ile) | Arkası görünsün |
| Üst ve alt boru | 2,0 m, ø0,03 | koyu metal | |

### 6. Alçak ahşap çit — `kargola_ahsap_cit.glb`

Genişleme arsalarının çevresindeki alçak ahşap çit, **2,0 m'lik modül**, Z ekseni boyunca uç uca.
Yükseklik **0,7 m**.

| Parça | Ölçü (m) | Renk | Not |
|---|---|---|---|
| Direk | 1 adet, **-Z ucunda**, 0,08×0,7×0,08, tepesi sivri ya da pahlı | `#C9B48A` | |
| Yatay kuşak | 2 adet, 0,3 ve 0,6 m'de, 2,0×0,04×0,03 | `#B59E72` | Ahşap damar dokusu |

---

## Teslim sonrası (Claude Code yapar)

**Durum (6 Ara 2026):** altı model teslim edildi ve oyuna bağlandı (`assets/models/design/`: tunnel, dumpster,
dock_bumper, water_cooler, wire_fence, wood_fence). Tünel iki uçta ±90° çevrildi.

- Tünel: `Building._build_road_tunnels` iki uçta modeli kullanır (sağ uç 180° çevrilir); `ampul` gece yanar.
- Çöp konteyneri: `govde` yeşil ve laciverte boyanır. Rampa tamponu: kapı önlerindeki sarı kutuların yerine.
- Su sebili: `Props.office` içindeki beyaz kutu ve silindirin yerine.
- Çitler: kamyon sahası ve genişleme arsalarında modüller uç uca dizilir (uzunluğa göre hafif esnetilir);
  X boyunca uzanan kenarlarda 90° çevrilir. Dosya yoksa kod çizimi yedek kalır.
