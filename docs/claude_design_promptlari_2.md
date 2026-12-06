# Claude Design model promptları — 2. tur (kodla çizilen nesneler)

**Durum (6 Ara 2026):** 25 modelin hepsi teslim edildi ve oyuna bağlandı. Eklem noktaları dosyada orijinde
geldiği için kapı, uzuv ve kol menteşeleri kodda parça kutusundan hesaplanıyor (`Props.repivot`).

Bu turda oyunda şimdilik kutu ve silindirlerle **kodla çizilen** nesneler modele dönüşüyor. Bunlar zaten
projeye ait; amaç görünümü iyileştirmek. Ölçüler oyundaki kodla birebir aynıdır: modele geçince yerleşim,
raf yuvaları ve animasyonlar bozulmasın diye bunlara sadık kal.

Teslim: GLB, dokulu (1. turdaki gibi gömülü PNG, en çok 512 px). Dosyaları
`C:\Users\fehmi\Desktop\asset\tur2` klasörüne **tablodaki adla** koy.

## Her prompta eklenecek ortak kurallar

```
Kargola adlı depo-yönetim oyunu için low-poly, hafif stilize 3B model üret.
Çıktı: tek GLB. Y yukarı, birim metre. Modelin tabanının ortası (0,0,0) noktasında, ön yüzü -Z
yönüne baksın. Dokular GLB içine gömülü PNG olsun (en çok 512 px); dokulu her parçada UV olsun.
Her parçaya anlamlı adlı ayrı malzeme ver. Logo, marka, yazı yok. İzometrik kameradan 6–25 m
uzaktan bakılacak: silüet net, renkler canlı ama yumuşak. Gizli iç yüzey üretme.
Ölçülere ve parça adlarına (varsa) birebir uy; adı verilen parçalar ayrı nesne (node) olmalı.
```

**Oyunun boyayacağı malzemeler:** bazı parçaların rengi oyunda değişir (firma rengi, yelek rengi). Bu
parçaların malzemesini **tam olarak verilen adla** ve **beyaz/açık gri, dokusuz ya da gri tonlu dokuyla**
yap; oyun rengi kendisi verir.

**Menteşe/eklem noktası:** dönen parçalarda (kapı, kol, bacak) parçanın **orijini dönme noktasında**
olmalı. Claude Design'a bunu açıkça yaz: "DoorL nesnesinin pivotu sol menteşe kenarında".

Renk paleti: lacivert `#3D5A80`, koyu lacivert `#2B3A55`, uyarı sarısı `#F2C230`, raf turuncusu
`#E9731C`, raf siyahı `#2A2D33`, metal `#8E959E`, koyu metal `#4A5059`, ahşap `#C89A62`, koyu ahşap
`#9C7246`, karton `#C8A06A`, bant `#E9D9A8`, kauçuk `#1E2024`, mavi `#2459B0`, yeşil `#2ECC71`.

## Dosya listesi ve öncelik

| Öncelik | Dosya | Nesne | Zorluk |
|---|---|---|---|
| 1 | `kargola_kamyon.glb` | Kargo/tedarik kamyonu | Orta (kapılar, firma rengi) |
| 1 | `kargola_raf.glb` | Depo rafı (ürün rafı) | Kolay (ölçüler kritik) |
| 1 | `kargola_paketleme_masasi.glb` | Paketleme masası | Kolay |
| 1 | `kargola_toplayici_robot.glb` | Toplayıcı robot | Kolay |
| 1 | `kargola_paketleme_robotu.glb` | Paketleme robot kolu | Orta (dönen kol) |
| 1 | `kargola_palet.glb` | Palet | Kolay |
| 2 | `kargola_calisan.glb` | Çalışan (erkek) | Zor (eklemler) |
| 2 | `kargola_calisan_kadin.glb` | Çalışan (kadın) | Zor (eklemler) |
| 2 | `kargola_bant_modulu.glb` | Rulolu konveyör, 1 m modül | Orta (uç uca eklenir) |
| 2 | `kargola_bant_ucu.glb` | Konveyör uç tamburu | Kolay |
| 2 | `kargola_ayirici_kizak.glb` | Ayırıcı kızağı | Kolay |
| 2 | `kargola_ayirici_kol.glb` | Ayırıcı kolu | Kolay |
| 3 | `kargola_bantlama_makinesi.glb` | Otomatik bantlama makinesi | Kolay |
| 3 | `kargola_bant_makinesi.glb` | Masa bant makinesi (küçük) | Kolay |
| 3 | `kargola_etiket_otomati.glb` | Etiket otomatı | Kolay |
| 3 | `kargola_el_arabasi_platform.glb` | Oyuncunun ittiği platformlu araba | Kolay |
| 3 | `kargola_koli.glb` | Karton koli (birim küp) | Kolay |
| 3 | `kargola_sarj_istasyonu.glb` | Robot şarj istasyonu | Kolay |
| 3 | `kargola_tavan_lambasi.glb` | Salon tavan lambası | Kolay |
| 3 | `kargola_sokak_lambasi.glb` | Dış alan direk lambası | Kolay |
| 3 | `kargola_agac_yuvarlak.glb`, `kargola_agac_konik.glb`, `kargola_cali.glb` | Ağaçlar, çalı | Kolay |
| 3 | `kargola_varil.glb`, `kargola_soyunma_dolabi.glb` | Batı duvarı süsleri | Kolay |

---

## Öncelik 1

### Kamyon — `kargola_kamyon.glb`

Kutu kasalı orta boy kargo kamyonu. Genel ölçü **1,8 × 2,55 × 5,3 m** (G×Y×U); ön (kabin) **-Z**.

| Parça (nesne adı) | Ölçü / konum (m) | Malzeme / renk | Not |
|---|---|---|---|
| Şasi | 1,6×0,22×4,7, alt yüz 0,35 m'de | koyu metal | |
| Kabin | 1,66×1,45×1,25, kasanın önünde | malzeme adı **`firma_rengi`** | Oyun firma rengine boyar |
| Kabin tavan rüzgârlığı | 1,66×0,25×0,9 | **`firma_rengi`** | |
| Ön cam + yan camlar | ön 1,5×0,55, yan 0,6×0,45 | koyu cam `#23313D`, hafif yansıma | |
| Farlar, aynalar, ızgara, tampon | | `#FFF4C8` far, koyu metal | |
| Kasa | 1,76×1,85×3,4, taban 0,62 m | beyaz `#F1F2F0`, dikey nervürler | |
| **Kasa yan panoları** | her yanda 2,9×1,15 alan, merkezi 1,6 m yükseklikte | düz beyaz, **nervürsüz, boş** | Oyun buraya firma logosu ve adını basar |
| Kasa alt şeridi | 1,8×0,2, 0,72 m | **`firma_rengi`** | |
| Kasa içi (arka) | arka ağızda koyu iç yüzey | `#3A3F46` | Kapı açılınca görünür |
| **`DoorL`**, **`DoorR`** | her kanat 0,9×1,82×0,05 | açık gri `#D5D8DC`, kol, kilit çubuğu | Ayrı nesne; pivot dış kenardaki menteşede (DoorL sol kenar, DoorR sağ kenar); kanatlar dışa 180° açılabilmeli |
| Stop lambaları | 2 adet, arka altta | `#D84A3A` | |
| Tekerlekler | 6 adet (önde 2, arkada çift dingil 4), çap 0,68 | kauçuk + jant `#B9BEC4` | |

### Depo rafı — `kargola_raf.glb`

Endüstriyel 4 katlı palet rafı. Genel ölçü **2,0 × 2,25 × 0,86 m** (G×Y×D); ön **-Z** (ürünler önden
alınır). **Ürün yok**, raf boş gelsin; ürünleri ve tepedeki ürün kartını oyun koyar.

| Parça | Ölçü / konum (m) | Renk | Not |
|---|---|---|---|
| Dikme | 4 adet, 0,06×2,25×0,06; x = ±0,95, z = ±0,4 | `#2A2D33` | Delikli profil dokusu |
| Ayak plakası | 0,14×0,03×0,14 | `#F2C230` | |
| Yan çaprazlar | her yanda zikzak, 0,03 kesit | `#2A2D33` açık ton | |
| Kiriş | her katta ön ve arka, 1,9×0,08×0,05 | `#E9731C` | |
| **Tabla** | 1,86×0,025×0,78; **üst yüzleri 0,14 / 0,66 / 1,18 / 1,70 m'de** | ahşap `#D9B98A` | Yükseklikler kritik: ürünler bunlara oturur |
| Tepe kirişi | 1,9×0,08×0,05, 2,21 m'de, ön ve arka | `#E9731C` | Ürün kartı ön kirişe asılır |

### Paketleme masası — `kargola_paketleme_masasi.glb`

Genel ölçü **1,92 × 0,92 × 0,86 m**; tabla üstü **0,86 m**. İşçi masanın önünde (-Z tarafı) durur.

| Parça | Ölçü / konum (m) | Renk | Not |
|---|---|---|---|
| Tabla | 1,92×0,06×0,86 | ahşap `#C89A62`, ön kenar `#9C7246` | |
| Ayaklar | 4 adet, 0,06 kesit | koyu metal | |
| Alt raf | 1,8×0,03×0,74, 0,22 m'de | metal | |
| Alt rafta katlı karton yığını | 4 levha 0,7×0,55 + bir koli 0,4×0,3×0,35 | karton | |
| Bant tabancası | sol önde (x −0,72), 0,2×0,1×0,12 + rulo | kırmızı `#C0392B` + bant | |
| Etiket yazıcı | sol arkada (x −0,72, z +0,25), 0,22×0,16×0,2, önünden beyaz etiket çıkar | `#F4F4F2` | |
| **Sağ yarı** | x 0 … +0,96 | **boş bırak** | Oyun buraya ekran ve ürünleri koyar |

### Toplayıcı robot — `kargola_toplayici_robot.glb`

Tekerlekli, üstünde taşıma tablası olan depo robotu. Genel ölçü **0,64 × 1,06 × 0,74 m**; ön **-Z**.

| Parça | Ölçü / konum (m) | Renk | Not |
|---|---|---|---|
| Gövde | 0,62×0,22×0,72, 0,06–0,28 m | mavi `#2459B0` | Yuvarlatılmış köşeler |
| Tampon şeridi | gövde altı çevresi, 0,04 | `#F2C230` | |
| Tekerlekler | 4 adet, çap 0,14 | kauçuk | |
| Taşıma tablası | 0,56×0,04×0,5, **üst yüzü 0,32 m'de**, kenarlıklı | metal | Koliler bunun üstüne dizilir |
| Direk | 0,1×0,7×0,1, arka ortada (+Z kenarı) | metal | |
| Ekran başlığı | direğin tepesinde 0,3×0,16×0,06, ekran öne bakar | koyu + ekran `#5EE0FF` | |
| Sensör/ışık | önde küçük LIDAR kubbesi, yanlarda durum ışığı | koyu, yeşil | |

### Paketleme robotu — `kargola_paketleme_robotu.glb`

Masaya sabit endüstriyel robot kol. Genel ölçü yaklaşık **0,4 × 0,7 × 0,75 m**.

| Parça (nesne adı) | Ölçü / konum (m) | Renk | Not |
|---|---|---|---|
| Taban | silindir ø0,4 × 0,12 | `#4C5A6B` | Sabit |
| **`Arm`** | tabanın üstünde (pivot **0, 0,12, 0**), Y ekseninde döner | | Aşağıdakiler `Arm`'ın çocukları |
| Alt kol | silindir ø0,16 × 0,5, dikey | `#F2C230` | |
| Omuz eklemi | küre ø0,18, 0,52 m'de | `#4C5A6B` | |
| Üst kol | 0,08×0,08×0,5, omuzdan öne (-Z) uzanır | `#F2C230` | |
| Tutucu (gripper) | ucunda 0,18×0,06×0,06, iki parmak | metal | |

### Palet — `kargola_palet.glb`

Standart ahşap palet **1,2 × 0,144 × 0,8 m** (U×Y×G). Üst tahtalar 5–7 adet, alt kızaklar 3 adet,
aralarda 9 takoz. Ahşap `#C89A62`, kızaklar `#9C7246`, hafif yıpranmış ahşap dokusu.

---

## Öncelik 2

### Çalışan — `kargola_calisan.glb` ve `kargola_calisan_kadin.glb`

Baretli, reflektörlü yelekli depo çalışanı; stilize, tombul oranlar. Boy **1,52 m**; ön **-Z**.
Yürüme animasyonu kol ve bacakları ayrı döndürdüğü için **dört uzuv ayrı nesne** olmalı:

| Nesne adı | Pivot (dönme noktası) | İçerik |
|---|---|---|
| **`LegL`** | (−0,09, 0,62, 0) kalça | Sol bacak (pantolon `#34495E`) + ayakkabı (kauçuk) |
| **`LegR`** | (+0,09, 0,62, 0) kalça | Sağ bacak + ayakkabı |
| **`ArmL`** | (−0,235, 1,08, 0) omuz (kadında ±0,225) | Sol kol (beyaz tişört kolu) + el (ten `#E8B58C`) |
| **`ArmR`** | (+0,235, 1,08, 0) omuz | Sağ kol + el |
| Gövde (adı serbest) | — | Tişört `#ECECEC`, yelek, kafa, baret |

- Yelek malzemesi adı **`yelek`**, baret malzemesi adı **`kask`**: ikisini de **beyaz** yap, oyun boyar.
  Yelekte gri reflektör bantları ayrı malzeme olsun.
- Gövde 0,62–1,13 m arası (omuz genişliği 0,38), kafa ø0,3 yaklaşık 1,3 m'de, baret siperi önde.
- Kadın: baretin altından taşan kahverengi saç `#5A3420` ve arkada at kuyruğu, omuzlar biraz dar.
- Uzuvlar düz aşağı sarkık (T-poz değil), yüz basit (göz noktaları yeterli).

### Konveyör modülü — `kargola_bant_modulu.glb`

Rulolu taşıma bandının **1,0 m uzunluğunda** tekrarlanabilir parçası; oyun bunları **Z ekseninde uç
uca** dizer. Bu yüzden iki ucu kesik ve birbirine dikişsiz eklenmeli; uçta tambur, kapak yok.

| Parça | Ölçü / konum (m) | Renk | Not |
|---|---|---|---|
| Rulolar | 8 adet, ø0,07 × 0,54, X ekseninde yatay, 0,125 arayla; **üstleri 0,46 m** | parlak metal `#B8BEC6` | Bant üst yüksekliği kritik |
| Yan korkuluklar | 2 adet, 0,06×0,14×1,0, x = ±0,31 | `#3A4048`, üst kenarı sarı şerit | Z boyunca tam uzunluk |
| Taban sacı | 0,56×0,03×1,0 | `#2D3036` | |
| Ayak çifti | modülün **ortasında** (z = 0) bir çift ayak, 0,05 kesit, x = ±0,28 + alt gergi | koyu metal | |

### Konveyör ucu — `kargola_bant_ucu.glb`

Bant uçlarına gelen büyük tambur ve kapak: silindir ø0,14 × 0,6 (X ekseninde), iki yanda yuvarlak yan
kapak, korkuluk uçları. Yükseklik bant modülüyle aynı (tambur ekseni 0,41 m).

### Ayırıcı kızağı — `kargola_ayirici_kizak.glb`

Ana banttan firma alanına koli indiren eğimli rulolu kızak: **1,1 × 0,6 m** düz parça (eğimi oyun verir),
6 rulo ø0,06 × 0,56 (Z boyunca dizili, X ekseninde değil: koli X yönünde kayar), iki yanda 0,12 yükseklikte
sarı korkuluk, taban sacı metal.

### Ayırıcı kolu — `kargola_ayirici_kol.glb`

Bant üstünde dönen yönlendirme paleti: dikey menteşe mili ø0,08 × 0,22 (pivot **mil ekseninde**,
orijin = mil tabanı), milden **-Z** yönüne uzanan 0,6 × 0,14 × 0,05 sarı `#F2C230` palet, mil
tepesinde küçük yeşil sinyal lambası.

---

## Öncelik 3

| Dosya | Ölçü (G×Y×D m) | Tarif |
|---|---|---|
| `kargola_bantlama_makinesi.glb` | 0,86×1,35×0,8 | Otomatik koli bantlama: `#4C5A6B` gövde (0,6 yükseklik), üstünde 5 metal rulo, iki sarı dikme ve üst sarı köprü, köprüde bant rulosu, önde yeşil düğme |
| `kargola_bant_makinesi.glb` | 0,42×0,54×0,36 | Küçük masa bant makinesi: koyu gri gövde, sarı üst kol, iki metal dikme, bant rulosu, yeşil düğme |
| `kargola_etiket_otomati.glb` | 0,36×0,31×0,3 | Etiket yazıcı: açık gri gövde, mavi `#2459B0` kapak, önden çıkan beyaz etiket, yeşil LED |
| `kargola_el_arabasi_platform.glb` | 0,46×0,87×0,6 | Platformlu el arabası: mavi `#2F6FD6` platform 0,14 m'de, 4 küçük teker, arkada (+Z) 0,85 m tutma kolu. Ön -Z |
| `kargola_koli.glb` | 1×1×1 | Karton koli **birim küp** (oyun her koliyi boyuna göre ölçekler): karton dokusu, üstte ortadan geçen bant şeridi, kenar katlama çizgileri. Etiket yok |
| `kargola_sarj_istasyonu.glb` | 0,75×0,7×0,55 | Robot şarj istasyonu: `#3D6077` dolap gövde, önde yeşil-turkuaz `#75D6B5` şarj ekranı ve iki şarj kontağı, tabanda sarı-siyah ikaz şeridi |
| `kargola_tavan_lambasi.glb` | ø0,68×1,3 | Endüstriyel sarkıt lamba: 1 m kablo, koyu `#2A2E33` kubbe abajur (ø0,68, 0,26 yükseklik); orijin kablonun **tepesinde**, lamba aşağı sarkar; ampul malzeme adı **`ampul`** (oyun yakar) |
| `kargola_sokak_lambasi.glb` | 0,3×4,2×1,2 | Direk lamba: koyu metal direk 4 m, tepede öne (-Z) uzanan kol ve düz LED armatür; ampul malzeme adı **`ampul`** |
| `kargola_agac_yuvarlak.glb` | ø1,8×2,8 | Low-poly yaprak top ağaç, kahverengi gövde `#7A5534`, yeşil `#5E9E4A` iki üç yaprak kümesi |
| `kargola_agac_konik.glb` | ø1,7×2,9 | Low-poly çam/konik ağaç, aynı renkler, koyu yeşil `#3F7D3A` |
| `kargola_cali.glb` | 0,9×0,6×0,9 | Yuvarlak çalı kümesi, 3–4 top, yeşil tonlar |
| `kargola_varil.glb` | ø0,48×0,8 | Metal varil, iki yatay çember, üstte kapak ve tıpa; malzeme adı **`varil`**, beyaz (oyun mavi/yeşil boyar) |
| `kargola_soyunma_dolabi.glb` | 0,5×1,8×0,45 | Metal soyunma dolabı: lacivert `#3D5A80` gövde, havalandırma yarıkları, kulp `#C9CED6`; ön -Z |

---

## Teslim sonrası (Claude Code yapar)

- Modeller `assets/models/design/` altına İngilizce adlarla kopyalanır; `Props` içindeki kod çizimleri
  modellerle değiştirilir (dosya yoksa kodla çizim yedek olarak kalır).
- `firma_rengi`, `yelek`, `kask`, `varil` malzemeleri koddan boyanır; `ampul` gece aydınlatmasına bağlanır.
- Kamyon kapıları (`DoorL`/`DoorR`), çalışan uzuvları, robot kolu (`Arm`) ve ayırıcı kolu mevcut
  animasyonlara bağlanır; raf, bant ve masa yükseklikleri testlerle denetlenir.
