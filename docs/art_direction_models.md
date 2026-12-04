# Kargola model standardı

## Görsel hedef

- İzometrik kamera ve 22 × 13 başlangıç salonunda okunabilen, sade düşük poligonlu depo görünümü.
- Ürünler tek bakışta ayırt edilsin; raflarda en geniş kenar yaklaşık 0,33 m, yükseklik en çok 0,46 m gösterim alanına sığsın.
- Kenney Furniture modelleri, elde modellenen ürünlerle aynı ölçekleme ve taban hizalamasından geçsin. Kaynak modelin dünya ölçeğine güvenilmesin.
- Ana malzemeler mat veya hafif metalik kalsın; küçük ürün yüzeylerine yazı/doku basılmasın. Etiket metni oyun içinde çizilsin.
- Model pivotu raf tabanının ortasında ve y=0'da; dönüş +z yönü kamera tarafına bakacak şekilde `ProductModels.fit` / `_display` ile normalize edilir.

## Seçilen varlıklar

Klavye, monitör ve kahve makinesi ürünleri Kenney Furniture Pack OBJ ağlarıyla gösterilir. Kaynak `assets/kenney/furniture/License.txt` içinde CC0 olarak lisanslanmıştır. OBJ ağları Godot'ta `ArrayMesh` olarak yüklenir; mevcut ürün gösterim ölçeği ve raf hizası korunur. Diğer ürünler mevcut GLB varlıklarını veya kodla üretilen düşük poligonlu modelleri kullanmaya devam eder.

Makinece okunabilir kaynak, rol, pivot ve doğrulama durumu `assets/models/model-manifest.json` içindedir. Bu üç yeni kullanımda geometri sınırları ve raf gösterim ölçüleri test edilir; nihai oyundaki görünüm için gerçek çözünürlükte görsel kontrol ayrıca gerekir.
