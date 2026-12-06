# Claude Design model promptları (üçüncü taraf modellerin yerine)

**Durum (6 Ara 2026):** 22 modelin hepsi teslim edildi ve oyuna bağlandı; Kenney, Quaternius ve
`shelves_double/` silindi. Bu belge yeni model üretirken şablon olarak duruyor.

Amaç: oyundaki her 3B model projeye ait olsun (Kenney ve Quaternius CC0 modelleri ile kaynağı
bilinmeyen malzeme rafı çıkacak). Her modeli Claude Design'da üret, GLB olarak dışa aktar ve
`C:\Users\fehmi\Desktop\asset` klasörüne **tablodaki dosya adıyla** koy.

## Her prompta eklenecek ortak kurallar

Aşağıdaki bloğu her istekte modelin tarifinin başına yapıştır:

```
Kargola adlı depo-yönetim oyunu için low-poly 3B model üret.
Çıktı: tek GLB dosyası. Y ekseni yukarı, birim metre. Modelin tabanının ortası (0,0,0)
noktasında olsun, ön yüzü -Z yönüne baksın. Doku/resim dosyası kullanma: her parçaya düz
renkli, adı anlamlı ayrı bir malzeme ver (ör. "govde", "cam", "lastik"). Logo, marka, yazı yok.
Oyun izometrik kameradan 8–25 m uzaktan bakıyor: silüet net, renkler canlı ama yumuşak,
küçük detaylar abartılı ve okunaklı olsun. Kenarlarda hafif pah (bevel) olabilir.
Gizli iç yüzey üretme. Parça tablosundaki ölçülere sadık kal.
```

Renk paleti (oyunun genel tonu): lacivert `#3D5A80`, koyu lacivert `#2B3A55`, uyarı sarısı
`#E8B23A`, galvaniz gri `#C9CED6`, kırık beyaz `#F4F2EC`, karton `#C49A6C`, ahşap `#B08A5A`,
mavi `#2F6FD6`, yeşil `#2E8B57`, kırmızı `#D64545`, koyu `#222222`.

## Dosya listesi

| # | Dosya adı | Yerine geçtiği | Grup |
|---|---|---|---|
| 1 | `kargola_malzeme_rafi.glb` | `shelves_double/` | Depo |
| 2 | `kargola_tarayici_kapi.glb` | Kenney `factory/scanner-high` | Depo |
| 3 | `kargola_trafik_konisi.glb` | Kenney `car/cone` | Depo |
| 4–10 | `kargola_araba_sedan.glb`, `_suv.glb`, `_hatchback.glb`, `_van.glb`, `_taksi.glb`, `_suv_luks.glb`, `_spor.glb` | Kenney Car Kit (7 araba) | Araçlar |
| 11 | `kargola_ofis_masasi.glb` | Kenney `desk` | Ofis |
| 12 | `kargola_ofis_sandalyesi.glb` | Kenney `chairDesk` | Ofis |
| 13 | `kargola_dolap.glb` | Kenney `bookcaseClosedDoors` | Ofis |
| 14 | `kargola_saksi.glb` | Kenney `pottedPlant` | Ofis |
| 15 | `kargola_monitor.glb` | Kenney `computerScreen` (ofis + ürün) | Ofis/ürün |
| 16 | `kargola_klavye.glb` | Kenney `computerKeyboard` (ofis + ürün) | Ofis/ürün |
| 17 | `kargola_kahve_makinesi.glb` | Kenney `kitchenCoffeeMachine` (ofis + ürün) | Ofis/ürün |
| 18 | `kargola_defter.glb` | Kenney `books` | Ürün |
| 19 | `kargola_masa_lambasi.glb` | Kenney `lampSquareTable` | Ürün |
| 20 | `kargola_yastik.glb` | Kenney `pillow` | Ürün |
| 21 | `kargola_hoparlor.glb` | Kenney `speakerSmall` | Ürün |
| 22 | `kargola_sirt_cantasi.glb` | Quaternius Backpack | Ürün |

---

## Depo

### 1. Malzeme rafı — `kargola_malzeme_rafi.glb`

Genel ölçü 2,0 × 0,45 × 1,7 m (G×D×Y). Çift bölmeli açık metal endüstriyel raf, iki modül yan
yana, ortada ortak dikme. Üçgen 300–900.

| Parça | Adet | Ölçü (m) | Renk | Not |
|---|---|---|---|---|
| Dikme (L profil) | 6 | 0,05×0,05×1,7 | `#3D5A80` | Ön/arka; sol, orta, sağ |
| Raf tablası | 8 (4 kat × 2) | 0,97×0,43×0,03 | `#C9CED6` | 0,12 / 0,55 / 0,98 / 1,41 m'de |
| Tabla ön dudağı | 8 | 0,97×0,01×0,05 | `#E8B23A` | Uyarı bandı |
| Arka çapraz gergi (X) | 2 | 0,02 kesit | `#2B3A55` | Her modülün arkasında |
| Ayak pabucu | 6 | 0,08×0,08×0,02 | `#222222` | |
| Kapaklı saklama kutusu | 3 | 0,35×0,3×0,22 | `#2F6FD6`, kapak `#1E4FA8` | Tablalara dağıt |
| Bant rulosu yığını | 2 | silindir ø0,1 × 0,05, üçlü yığın | `#B08A5A` | |
| Streç film rulosu | 1 | silindir ø0,1 × 0,45, yatay | `#DDE6EE` | |
| Katlanmış karton yığını | 2 | 0,4×0,3×0,08 | `#C49A6C` | |
| Etiket rulosu kutusu | 1 | 0,15×0,15×0,1 | `#F4F2EC`, şerit `#E8B23A` | |
| İş eldiveni çifti | 1 | yassı basit form | `#E8B23A` | |

### 2. Tarayıcı kapı — `kargola_tarayici_kapi.glb`

Konveyör hattına yerleşen barkod/hacim tarama kapısı; altından koliler geçer. Genel ölçü
1,8 × 0,5 × 1,3 m (G×D×Y; genişlik bant boyunca değil, bandın **enine**). Ortada 1,2 m genişlik,
0,9 m yükseklikte boşluk. Üçgen 200–600.

| Parça | Adet | Ölçü (m) | Renk | Not |
|---|---|---|---|---|
| Yan ayak (kolon) | 2 | 0,25×0,5×1,3 | `#3D5A80` | |
| Üst kiriş/kutu | 1 | 1,8×0,5×0,35 | `#2B3A55` | Altta ön/arka kenarlarda pah |
| Tarama camı (alt yüz) | 1 | 1,2×0,3×0,02 | `#5FD3F3` | Kirişin alt yüzünde parlak şerit |
| Durum lambası | 1 | ø0,08 × 0,1 | `#2E8B57` | Kirişin üstünde, ortada |
| Uyarı şeridi | 2 | 0,25×0,01×0,1 | `#E8B23A` + `#222222` çapraz | Kolonların önünde |
| Ayak plakası | 2 | 0,35×0,6×0,03 | `#222222` | |

### 3. Trafik konisi — `kargola_trafik_konisi.glb`

Ölçü 0,4 × 0,4 × 0,6 m. Kare taban 0,4×0,4×0,04 `#222222`; koni gövde (taban ø0,32, uç ø0,05)
`#F07A1E`; gövdede iki yatay yansıtıcı bant `#F4F2EC` (0,2 m ve 0,4 m'de, 0,06 m kalın). Üçgen 80–250.

---

## Araçlar (otopark ve yoldaki arabalar)

Yedi arabanın ortak kuralları (her araba promptuna ekle):

```
Stilize, oyuncak gibi tombul low-poly araba. Gerçek marka/model taklidi olmasın.
Tekerlekler ayrı nesne: lastik #222222, jant #C9CED6. Camlar tek parça koyu #2B3A55,
hafif parlak. Farlar #F4F2EC, stoplar #D64545. Ön yüz -Z. Üçgen 600–1500.
```

| # | Dosya | Ölçü (G×Y×U m) | Gövde rengi | Ayırt edici şekil |
|---|---|---|---|---|
| 4 | `kargola_araba_sedan.glb` | 1,5×1,4×2,6 | `#2F6FD6` | Üç hacimli: kaput, kabin, bagaj belirgin |
| 5 | `kargola_araba_suv.glb` | 1,5×1,45×2,6 | `#2E8B57` | Yüksek gövde, tavan rayları, kalın tekerlek |
| 6 | `kargola_araba_hatchback.glb` | 1,35×1,25×2,4 | `#D64545` | Kısa arka, eğik arka cam, küçük spoyler |
| 7 | `kargola_araba_van.glb` | 1,5×1,5×2,8 | `#F4F2EC` | Kutu gövde, sürgülü yan kapı çizgisi, kısa burun |
| 8 | `kargola_araba_taksi.glb` | 1,5×1,6×2,7 | `#E8B23A` | Sedan gövde, tavanda küçük taksi kutusu (yazısız, `#222222` + `#F4F2EC` damalı şerit) |
| 9 | `kargola_araba_suv_luks.glb` | 1,5×1,5×2,85 | `#222222` | Uzun SUV, krom ızgara `#C9CED6`, büyük jant |
| 10 | `kargola_araba_spor.glb` | 1,35×1,15×2,6 | `#F07A1E` | Alçak, uzun kaput, kısa kabin, arka kanat |

---

## Ofis köşesi (depo içindeki yönetici masası)

### 11. Ofis masası — `kargola_ofis_masasi.glb`

Ölçü 1,6 × 0,75 × 0,8 m (G×Y×D). Tabla 1,6×0,04×0,8 `#B08A5A`; sol tarafta 3 çekmeceli
dolap gövdesi 0,45×0,7×0,75 `#C9CED6`, çekmece kulpları `#222222`; sağda iki metal ayak
(0,05×0,71×0,7, `#2B3A55`) ve aralarında alt gergi. Üçgen 150–400.

### 12. Ofis sandalyesi — `kargola_ofis_sandalyesi.glb`

Ölçü 0,6 × 1,0 × 0,6 m. Beş kollu yıldız ayak `#222222` ve uçlarda 5 küçük teker; amortisör
mili `#C9CED6`; oturak 0,5×0,08×0,48 ve sırtlık 0,46×0,5×0,06 `#3D5A80` (yumuşak, köşeler yuvarlak);
iki kolçak `#222222`. Üçgen 300–700.

### 13. Dolap — `kargola_dolap.glb`

Ölçü 0,8 × 1,8 × 0,45 m. Kapaklı ofis/klasör dolabı: gövde `#C9CED6`, iki kanatlı alt kapak
(0,9 m yükseklik) `#3D5A80`, üst kısım açık rafta klasör sırtları (8–10 dar kutu, karışık
`#2F6FD6`, `#E8B23A`, `#2E8B57`, `#D64545`), dikey kulplar `#222222`. Üçgen 200–500.

### 14. Saksı bitkisi — `kargola_saksi.glb`

Ölçü 0,45 × 1,2 × 0,45 m. Konik saksı (üst ø0,4, alt ø0,3, yükseklik 0,4) `#F4F2EC`, ağzında
toprak diski `#5A4030`; ince gövde `#5A4030`; üstte 5–7 büyük yaprak kümesi (low-poly, köşeli)
`#2E8B57` ve `#3FA36B` karışık. Üçgen 120–400.

### 15. Monitör — `kargola_monitor.glb` (ofis ve ürün)

Ölçü 0,55 × 0,42 × 0,18 m. İnce çerçeveli ekran 0,55×0,33×0,03 `#222222`, ekran yüzü
`#2B3A55` hafif parlak, ekranda tek açık mavi `#5FD3F3` pencere dikdörtgeni (yazısız); boyun
`#C9CED6`; oval taban 0,22×0,015×0,16 `#C9CED6`. Üçgen 80–250.

### 16. Klavye — `kargola_klavye.glb` (ofis ve ürün)

Ölçü 0,44 × 0,03 × 0,14 m. Gövde `#2B3A55`; üstte tuşlar ayrı ayrı değil, 5 sıra halinde
hafif kabartılmış şeritler (`#3D5A80`), boşluk tuşu belirgin; sağ üstte küçük üç LED `#2E8B57`.
Arkaya doğru 5° eğim. Üçgen 60–250.

### 17. Kahve makinesi — `kargola_kahve_makinesi.glb` (ofis ve ürün)

Ölçü 0,28 × 0,36 × 0,34 m. Kutu gövde `#222222`, ön yüz panel `#C9CED6`; üstte su haznesi
(yarı saydam görünümlü `#9FC7E0`); önde çıkış ağzı ve altında damlama ızgarası `#C9CED6`;
ızgarada küçük beyaz fincan `#F4F2EC`; üst panelde iki yuvarlak düğme `#E8B23A`, `#2E8B57`.
Üçgen 120–400.

---

## Ürünler (raf ürünleri)

### 18. Defter — `kargola_defter.glb`

Ölçü 0,15 × 0,03 × 0,21 m (yatay duran). Ciltli defter: kapak `#3D5A80`, sırtta spiral
(6–8 halka, `#C9CED6`), sayfa kenarı `#F4F2EC` (üç yan), kapağı çapraz geçen lastik bant
`#E8B23A`. Üçgen 60–250.

### 19. Masa lambası — `kargola_masa_lambasi.glb`

Ölçü 0,18 × 0,42 × 0,18 m. Kare taban 0,16×0,03×0,16 `#222222`; ince kare gövde çubuğu
`#C9CED6`; kesik piramit kare abajur (alt 0,18, üst 0,12, yükseklik 0,16) `#E8B23A`, iç yüzü
`#F4F2EC`; tabanda küçük düğme `#D64545`. Üçgen 60–200.

### 20. Yastık — `kargola_yastik.glb`

Ölçü 0,45 × 0,45 × 0,14 m (dik duran, ön yüz -Z). Kenarları yuvarlak, ortası kabarık kare
yastık `#2F6FD6`; çevresinde biye `#F4F2EC`; ön yüzde basit geometrik desen (iki yatay şerit
`#E8B23A`, kabartma değil ayrı ince yüzey). Üçgen 80–300.

### 21. Hoparlör — `kargola_hoparlor.glb`

Ölçü 0,16 × 0,3 × 0,16 m. Kenarları yuvarlatılmış dik kutu gövde `#2B3A55`; önde büyük woofer
(ø0,12) ve üstte küçük tweeter (ø0,05), koniler `#222222`, halkalar `#C9CED6`; arkada küçük bas
deliği; altında 4 lastik ayak. Üçgen 150–400.

### 22. Sırt çantası — `kargola_sirt_cantasi.glb`

Ölçü 0,32 × 0,45 × 0,18 m. Yuvarlak üstlü gövde `#2E8B57`; ön cep 0,24×0,18×0,05 `#2B3A55`
fermuar çizgisi `#E8B23A`; üstte tutma sapı; arkada iki omuz askısı `#222222` (gövdeden hafif
ayrık); yan cepte su şişesi silüeti `#C9CED6`. Üçgen 300–800.

---

## Teslim sonrası (Claude Code yapar)

1. Dosyaları `assets/models/design/` altına İngilizce adlarla kopyalar.
2. `ProductModels.MODELS`, `Props.furniture`, `Props.car`, `Props.kenney` çağrılarını yeni
   modellere bağlar; ölçek `load_fit` ile oturtulur.
3. `assets/kenney/`, `assets/models/cc0/`, `assets/models/shelves_double/` silinir; lisans ekranı,
   `docs/lisans_kaydi.md` ve `model-manifest.json` güncellenir.
4. Testler + ekran görüntüleriyle kontrol.
