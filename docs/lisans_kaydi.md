# Kargola — üçüncü taraf varlık ve lisans kaydı

Hazırlanma: 4 Aralık 2026. Bilgiler depodaki dosyalardan okundu; model kaynak sayfaları
**henüz bulunmadı ya da teyit edilmedi**. `—` olan alanları modeli indiren kişi doldurmalı.
Bu belge hukuki görüş değildir.

Kullanıcı notu (4 Ara 2026): bölüm 1'deki modellerin hepsi ücretsiz/açık kaynak sitelerden alındı.
Ücretsiz olmak tek başına yetmez: lisans türü (CC0, CC BY, Fab Standard…) atıf ve depoda ham dosya
paylaşımı kurallarını belirler; bu yüzden her modelin lisans adı yine de yazılmalı.

Durum: ✅ lisans dosyası depoda · ❓ kaynak ve lisans bilinmiyor

## 1. Kaynağı bilinmeyen modeller (doldurulacak)

Hepsi `assets/models/` altında; 29 Kasım 2026'da eklendi (`4bd0d2b`, "verilen modeller";
el arabası dokusu `a8ecc0f`).

| # | Dosya | Oyunda | Dosyanın içindeki ipucu | Sayfa URL | Yazar | Lisans | İndirme tarihi | Durum |
|---|---|---|---|---|---|---|---|---|
| 1 | ~~`fire_extinguisher.glb` + dokular~~ | **Silindi** (6 Ara 2026; yerine Claude Design modeli `assets/models/design/fire_extinguisher.glb`) | Üretici `fab-model-conversion`; `fire_extinguisher.fbx`, `Fire_Extinguisher_geo` | — | — | — | — | ❓ |
| 2 | ~~`free_pack_boxes.glb` + `_0.jpg`~~ | **Silindi** (6 Ara 2026; yerine Claude Design modeli `assets/models/design/carton_stack.glb`) | Üretici `fab-model-conversion`; `SM_Boxes_01…10`, malzeme `Boxesz_M` | — | — | — | — | ❓ |
| 3 | ~~`hand_truck.glb` + doku~~ | **Silindi** (6 Ara 2026; yerine Claude Design modeli `assets/models/design/hand_truck.glb`) | Üretici `fab-model-conversion`; kök düğüm `Sketchfab_model`, `Hand_Truck.obj` | — | — | — | — | ❓ |
| 4 | `shelves_double/` (gltf, bin, doku) | Malzeme rafı | Üretici `fab-model-conversion`; `Shelves_Double.obj` | — | — | — | — | ❓ |
| 5 | ~~`lowpoly_objects_pack.glb` + `_0.png`~~ | **Silindi** (4 Ara 2026, kullanılmıyordu) | Üretici `fab-model-conversion`; `Sketchfab_model`, tek ağ `baby_rake` | — | — | — | — | — |
| 6 | ~~`books_lowpoly.glb`~~ | **Silindi** (6 Ara 2026; yerine Kenney Furniture Kit `books.glb`, CC0) | Blender dışa aktarımı; `BOOKS_01`, `BOOKS_02`, malzeme `livre page` | — | — | — | — | ❓ |
| 7 | ~~`cafe_cup.glb`~~ | **Silindi** (6 Ara 2026; yerine Claude Design modeli `assets/models/design/mug.glb`) | Blender dışa aktarımı; `Cozy Cup`, `Lowpoly Cup` | — | — | — | — | ❓ |
| 8 | ~~`headphones.glb` + doku~~ | **Silindi** (6 Ara 2026; yerine Claude Design modeli `assets/models/design/earbuds.glb`) | Blender dışa aktarımı; `Headband`, `HeadphoneTexture(128)` | — | — | — | — | ❓ |
| 9 | ~~`phone/` (`Phone01.fbx`, `image00.png`)~~ | **Silindi** (4 Ara 2026, kullanılmıyordu) | FBX içindeki yol: `…\Chilong\Desktop\PhoneProp\Phone.blend` | — | — | — | — | — |

5 ve 9 kullanılmadığı için çalışma ağacından silindi; oyun paketine artık girmezler. Git geçmişinde ve
herkese açık depodaki eski commit'lerde durmaya devam ederler. 6 Ara 2026: defter Kenney (CC0), yangın tüpü, koliler, el arabası, kupa ve kulaklık Claude Design modelleriyle değiştirildi ve eski dosyalar silindi. Kaynağı bilinmeyen tek model kaldı: `shelves_double/` (malzeme rafı).

### Sayfayı bulunca bakılacaklar

1. İndirme geçmişi, Fab "My Library" ve Sketchfab indirmeleri en hızlı yol.
2. Lisans adını sayfadan aynen yaz; sayfanın ekran görüntüsünü sakla.
3. Karar:

| Sayfadaki lisans | Oyunda kullanım | Herkese açık depoda ham dosya | Yapılacak |
|---|---|---|---|
| CC0 | Evet | Evet | Kaydet |
| CC BY | Evet, atıfla | Evet, atıfla | Kaydet, oyun içine atıf ekle |
| CC BY-SA | Koşullu (aynı lisansla paylaşım) | Koşullu | Değiştirmek daha güvenli |
| NC içeren | Satılan oyunda hayır | — | Değiştir |
| ND içeren | Değiştirilmiş hâli dağıtılamaz | — | Değiştirmek daha güvenli |
| Fab Standard ya da mağaza lisansı | Genelde evet | Genelde **hayır** | Lisans metnini oku; ham dosyayı depodan ve geçmişten çıkar ya da depoyu gizle |
| Bulunamadı | Bilinmiyor | Bilinmiyor | CC0 modelle değiştir |

`Sketchfab_model` düğümü taşıyan dosyalar (3 ve silinen 5) Sketchfab kökenli görünüyor; ücretsiz Sketchfab
modellerinde CC BY yaygındır, yani atıf gerekebilir. Bu bir tahmindir, sayfadan teyit et.

Aday CC0 karşılıkları [arastirma_acik_kaynak.md](arastirma_acik_kaynak.md) içinde (koli, dekor).

Web araması (4 Ara 2026, ikinci tur): 7 modelden 6'sının sayfası bulunamadı; `free_pack_boxes` için zayıf
aday Fab "Wood Box Pack" (lisans alanı boş). Fab'de ücretsiz varlık CC-BY ya da Standard olur; Standard
lisanslı ham dosya herkese açık depoda risklidir. Ayrıntı: araştırma belgesi → "İkinci tur" A bölümü.

## 2. Lisansı depoda olanlar

| Varlık | Yer | Yazar | Lisans | Kanıt | Durum |
|---|---|---|---|---|---|
| Car Kit 3.1 | `assets/kenney/car/` | Kenney (kenney.nl) | CC0 | `License.txt` | ✅ |
| Factory Kit 3.0 | `assets/kenney/factory/` | Kenney | CC0 | `License.txt` | ✅ |
| Furniture Pack 1.0 | `assets/kenney/furniture/` | Kenney | CC0 | `License.txt` | ✅ |
| Furniture Kit 2.0 (books, lampSquareTable, pillow, speakerSmall) | `assets/kenney/furniture_kit/` | Kenney ([sayfa](https://kenney.nl/assets/furniture-kit)) | CC0 | `License.txt` (zip içinden) | ✅ 6 Ara 2026 |
| Backpack | `assets/models/cc0/backpack_quaternius.glb` | Quaternius ([Poly Pizza](https://poly.pizza/m/2g9Jm7kvIU)) | CC0 (sayfada; dosyada lisans metni yok) | Bu kayıt + araştırma belgesi | ✅ 6 Ara 2026 |
| Rubik yazı tipi | `assets/fonts/Rubik.ttf` | The Rubik Project Authors | SIL OFL 1.1 | `OFL.txt` | ✅ (dağıtım notu aşağıda) |

## 3. Projeye ait olduğu belirtilenler

| Varlık | Yer | Dayanak |
|---|---|---|
| Sesler ve müzik | `assets/sounds/` | README: kodla sentezlendi. Üretim betiği `tools/` içinde görülmedi |
| Dokular ve firma logoları | `assets/textures/` | README: kodla üretildi. Üretim betiği `tools/` içinde görülmedi |
| Kargola logosu ve simgesi | `assets/logo/`, `installer/kargola.ico` | README: Claude Design'da tasarlandı |
| Ürün ve depo süsü modelleri (18 GLB) | `assets/models/design/` | Kullanıcı Claude Design ile proje için üretti (6 Ara 2026); parça tablosu bu konuşmada verildi |

## 4. Oyunla birlikte dağıtılan metinler

Esc menüsü → **Lisanslar** (`src/ui/licenses_screen.gd`):

- **Godot Engine (MIT)** ve motorun içindeki bileşenlerin bildirimleri, motordan okunur
  ([Godot belgesi](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)).
- **Rubik (OFL 1.1):** `assets/fonts/OFL.txt`, iki dışa aktarma ayarında da pakete eklenir.
- **Kenney** paketleri: ad ve CC0 notu (zorunlu değil).

Bölüm 1'deki modeller bu ekranda **yok**. CC BY çıkan model olursa atfı
`LicensesScreen.build_text()` içine eklenir (eser adı, yazar, URL, lisans, yapılan değişiklik).

## 5. Yeni varlık eklerken

İndirmeden önce lisansı oku; bu tabloya ad, yazar, URL, lisans ve tarihi aynı commit'te ekle.
Raf ürünü ise `assets/models/model-manifest.json` kaydını da ekle.
