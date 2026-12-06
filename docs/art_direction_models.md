# Kargola model standardı

## Görsel hedef

- İzometrik kamera ve 22 × 13 başlangıç salonunda okunabilen, sade düşük poligonlu depo görünümü.
- Ürünler tek bakışta ayırt edilsin; raflarda en geniş kenar yaklaşık 0,33 m, yükseklik en çok 0,46 m gösterim alanına sığsın.
- Bütün modeller (assets/models/design) aynı ölçekleme ve taban hizalamasından geçsin. Kaynak modelin dünya ölçeğine güvenilmesin.
- Ana malzemeler mat veya hafif metalik kalsın; küçük ürün yüzeylerine yazı/doku basılmasın. Etiket metni oyun içinde çizilsin.
- Model pivotu raf tabanının ortasında ve y=0'da; dönüş +z yönü kamera tarafına bakacak şekilde `ProductModels.fit` / `_display` ile normalize edilir.

## Seçilen varlıklar

Bütün ürün ve süs modelleri projeye aittir ve `assets/models/design/` altındadır (Claude Design, 6 Ara 2026; lisans `assets/LICENSE-ASSETS.md`). 22 model (arabalar, ofis, raf, tarayıcı kapı, koni ve 8 ürün) GLB içine gömülü küçük PNG dokularla gelir (en çok 512 px), diğerleri düz renkli; önleri -z, taban ortası (0,0,0). Ürün gösterim ölçeği ve raf hizası `ProductModels.fit` ile korunur. Modüler çitler (tel ve ahşap, 2 m) Z boyunca uzanır, direkleri -z ucundadır; oyun bunları kenar boyunca dizip uzunluğa göre esnetir.

Makinece okunabilir kaynak, rol, pivot ve doğrulama durumu `assets/models/model-manifest.json` içindedir. Bu üç yeni kullanımda geometri sınırları ve raf gösterim ölçüleri test edilir; nihai oyundaki görünüm için gerçek çözünürlükte görsel kontrol ayrıca gerekir.
