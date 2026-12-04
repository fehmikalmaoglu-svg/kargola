# Kargola yapılacaklar planı

Bu plan, `oyun_yapilacaklar (1).xlsx` dosyasındaki 30 maddeyi mevcut proje yapısıyla eşleştirip uygulanma sırasına koyar. Excel'deki öncelik alanları plan önerisine göre doldurulmuştur; oyun değişikliklerine başlanan maddeler güncel kopyada “Devam Ediyor” olarak işaretlenmiştir. Dosyanın içindeki “listeye madde ekle” ve sarı sütunları doldur notları çalışma kitabının kullanım yönergesidir; proje talimatı olarak alınmamıştır.

## Öncelik sırası

Önce depo akışını ve robotları güvenilir hale getir; ardından arayüz ve ekonomik döngüyü iyileştir; sonra yeni yönetim sistemleri ve görsel cilaya geç. Her faz bittiğinde kayıt yükleme, gün geçişi ve en az bir sipariş döngüsü tekrar gözden geçirilsin.

## Faz 1 — Çekirdek hata ve robot akışı (P0)

1. **Robot rafların içinden geçiyor (#1).** Robotun görseli `WarehouseGrid.find_path` yol hücrelerinden ilerleyecek şekilde güncellendi. Rota hücre hücre kurulur, raf/engel içinden doğrusal kestirme yapmaz. Sahne üzerinde görsel doğrulama henüz yapılmadı.
2. **Robot çok yavaş (#2).** Toplayıcı ve mal kabul robotlarının süresine A* rota mesafesi eklendi; iki siparişlik turda temel iş süresi de artıyor. Robot, çalışan ve oyuncu ortak süre hesabını kullanıyor: her ek ürün için veri dosyasındaki oran kadar zaman ekleniyor, makineler ve paketleme yükseltmesi süreyi kısaltıyor. Oyuncu panelinde siparişe özgü kalan dakika gösteriliyor. Sahne üzerinde görsel süre kontrolü açık.
3. **İkinci robot alınamıyor (#3).** Sıralı satın alma korunuyor: yönetim ekranı zinciri başlıkta anlatıyor, kilitli kartta gereken önceki ekipmanı ve kendi fiyatını gösteriyor. `Automation.can_buy` için sıra/para/edinilmiş durum testleri var; sıra kuralı açıkça gösteriliyor.
4. **Otomasyon açılınca oyun tıkanıyor (#5) ve çoklu iş (#6).** Robot toplayıcı, oyuncunun `active_order_id` siparişini bilerek atlıyor; oyuncu da tek aktif sipariş/sepet üzerinden çalışıyor. Sipariş sahipliğini açık hale getir, iptal/yarım bırakma ve stok bekleme geçişlerini kapsa; oyuncu ile robotun aynı siparişi sahiplenmesini önle. Çoklu iş hedefini, bir siparişin raflarını tek turda toplama ve/veya birden çok siparişi sıraya alma şeklinde netleştirip arayüzle birlikte uygula. Otomasyon varken de oyuncunun başka siparişte çalışabildiğini, paketleyicinin işleri sırayla aldığını ve ilerlemenin kilitlenmediğini doğrula.
5. **Araçlar çakışıyor (#7).** Kargo ve tedarik araçları `_truck_jobs` ortak kuyruğundan tek tek geçiyor; kamyon çıkışı dönüş yönünü değiştirerek yol tünellerine bağlandı. Tedarik kapısı mal kabul için ayrı alt sıraya alındı; eski kayıtlar yüklemede yeni konuma taşınıyor ve oyuncu erişim karesi rampalardan ayrıldı. Mantık sahnesiz testlerden geçti; sahne üstü görsel kontrol bekliyor.

## Faz 2 — Erişilebilir depo ve okunaklı arayüz (P1)

6. **Açılan ürünlere raf yetmiyor (#4).** Depo başlangıçta 12 sabit raf yeriyle geliyor; bu güncellemede toplam yer 17'ye çıkarıldı. Dolu raf için “Boşalt” stoğu mal kabule aktarır; toplam adet korunur ve raf yeni ürüne atanabilir. Yeni yerleşim/kapasite artışı senaryosu ayrıca gözden geçirilmeli.
7. **Seviye/isim metni çakışıyor (#8).** Üst çubukta dar pencerede marka ve yıldızlar kademeli gizleniyor; seviye yüzdesi ayrı satırda kalıyor. Seviye penceresi kullanılabilir pencere genişliğine göre daralıyor, ortadaki bildirimler de genişliğe göre satır kırıyor. 131 test / 4.281 doğrulama geçti; farklı çözünürlüklerde elle sahne kontrolü bekliyor.
8. **Raf ürünleri küçük (#9).** Raf ürünlerinin görünür ölçüsü büyütüldü; 3D ağ sınırları rafın ürün alanını aşmadığı test ediliyor. Kamera uzaklığı ve dolu raftaki görsel ayrım için elle sahne kontrolü bekliyor.
9. **Rafa tıklama doğrudan çalışsın (#10).** Rafın kendisine veya hemen yanındaki boş kareye tıklama aynı raf nesnesine yönlenir; oyuncu rafın erişim karesine gider ve mevcut toplama/geri koyma akışı çalışır.
10. **Sipariş paneli açılıp kapansın (#22), kapalıyken sipariş hazırlansın (#23).** Panel aç/kapa düğmesi var. Panel gizliyken açık sipariş sayısı, sıradaki siparişi seçme ve masaya gitme için sabit kontroller eklendi. Sahne üzerinde görsel/etkileşim doğrulaması bekliyor.
11. **Sipariş toplarken birden fazla tıklama (#24).** Hareket sırasında dünya tıklamaları sıraya alınır; aynı hedefin ardışık tekrarı eklenmez, kuyruk dolunca oyuncuya bildirim verilir. Hareket tamamlanınca hedefler sırayla yürütülür.

## Faz 3 — Ekonomi ve işletme araçları (P1/P2)

12. **Ekonomi ve başlangıç temposu (#15).** `tools/balance_sim.gd` ile farklı tohumlarda ilk 15–30 günü ölç. Sipariş aralığı, ürün maliyet/fiyatı, kira, hedefler, seviye XP ve tedarik maliyetlerini birlikte ayarla. Başlangıçta sipariş kuyruğu yönetilebilir olmalı; iyi oyuncu büyümeli, geciken oyuncu da toparlanma şansı bulmalı. İlk ölçüm eklendi; aşağıdaki bulgulara göre ayar önerileri var, değerler bu ölçüm için değiştirilmedi.
13. **Memnuniyet sıfırdan başlasın (#16).** `star_start` 0 olarak ayarlı; yükleyici yıldız değerini kayıttan okuduğu için eski kayıtların puanı korunuyor. Üç tohum iyi bot ölçümünde puan ortalama 9. günde 5'e ulaştı; dikkatsiz profilde düşük kaldı. İlk 15 gün ölçüldü, uzun dönem dengesi açık.
14. **Çalışan alımı (#17).** Çalışanlar sekmesi, günlük aday listesi, beceri/maaş, işe alım bedeli, toplayıcı/paketleyici/boşta rolü, otomatik görev dağıtımı, iş ilerlemesi, ustalık ve günlük maaş eklendi. Çalışanlar, adaylar ve süren işler kayda yazılıyor; kayıt yüklemede çalışan sipariş sahipliği korunuyor. Sahnede doğrulama bekliyor.
15. **Yatırım giderini anlaşılır yap (#18).** Günlük raporda yatırım ayrı gider kalemi olarak kasadan düşen yatırım toplamına bağlanmıştı; çalışan işe alım bedeli de yatırım hanesine ekleniyor. Günlük maaş gideri ayrıca gösteriliyor. Rapor neti bu kalemleri bir kez sayıyor.
16. **Ürün fiyatlama (#19).** Stok ekranında birim satış fiyatı, maliyet/marj ve ±%5 fiyat düğmeleri var; fiyat ürün katalog değerinin %50–200 aralığında. Yeni sipariş fiyatı siparişe sabitleniyor, ürün pahalılaştıkça talep ağırlığı azalıyor; kayıt/yükleme fiyatları saklıyor. Yeni fiyat önerisi stok ve yoldaki tedariki hesaba katar: stok yüksekse fiyatı düşürür, azsa yükseltir; en az %30 brüt marjı korur ve ancak oyuncu “Öner”e basarsa uygulanır. Farklı ekran boyutlarında sahne kontrolü bekliyor.
17. **Dördüncü firma: oyuncunun kargosu (#20).** Kargola Kendi Kargom firması seviye 3'te açılır; ayrı rampası, alım saatleri, rampa kapasitesi ve indirimli kurye çağrısı var. Rampa yeri için eski kayıtlardaki mal kabulü taşınarak uyumluluk sağlandı. Ücret dengesi ve sahnede araç akışı kontrolü bekliyor.
18. **Kara Cuma ve sezon kampanyaları (#21).** Takvim verisiyle Kara Cuma ve Yılbaşı dönemleri eklendi. Etkinlik süresince sipariş aralığı kısalıyor, sipariş fiyatları indirimli sabitleniyor; başlangıç bildirimi var ve etkinlik durumu takvimden hesaplandığı için kayıt/yükleme ve gün geçişiyle sürüyor. Dengesi test edilecek.
19. **Pazarlama, reklam, ürün çıkarma (#29).** Üç özelliği ayrı kararlar olarak tasarla: reklam bütçesi ve talep, yeni ürün açma/tedarik/raf gereksinimi, kampanyayla etkileşim. Her seçeneğin maliyeti ve ölçülebilir sonucu ekonomi simülatöründe görülebilsin.

## Faz 4 — Depo ve otomasyon genişletmeleri (P2)

20. **Depo genişletme (#11).** `WarehouseGrid` bölge açmayı destekliyor ancak `game_data.json` içindeki `zones` boş. Satın alınabilir genişleme alanları, seviye/fiyat koşulları, yeni raf yerleri ve kayıt uyumluluğu ekle.
21. **Robot şarjı (#12).** Robot başına 100 birimlik enerji eklendi; çalışırken azalıyor, boşta doluyor. Satın alınan istasyon bekleme alanı yanına yerleşiyor ve şarj hızını artırıyor. Pil bittiğinde işin kalan süresi ve sipariş sahipliği korunuyor. İstasyon yeri sabit ve tek robot kapasitelidir; görsel/sahne kontrolü bekliyor.
22. **Paketleme sistemi yükseltmeleri (#13).** Yönetim ekranından üç seviyeli yatırım alınıyor; her seviye çalışan, robot ve artık elle paketleme ekranı için ortak süre hesabını kullanıyor ve oyuncunun el arabası kapasitesini artırıyor. Elle paketleme paneli kalan oyun dakikasını gösteriyor ve süre dolmadan paketin banda gönderilmesine izin vermiyor. Kayıt/yükleme, gider raporu ve seviye sınırı var.
23. **Stand/rampa yerleri (#14).** Depo yönetiminde her firma rampası için seviye koşullu, üç kademeli kapasite yatırımı var; her kademe dört paket daha tutuyor ve maliyeti günün yatırım giderine yazılıyor. Kapasite ve alım saati rampadaki tabelada gösteriliyor; sahne üzerinden ölçüm bekliyor.

## Faz 5 — Görsel sunum ve tam oyun turu (P2/P3)

24. **Daha gerçekçi modeller (#25).** İzometrik ölçü ve raf gösterim sınırı belgelendi. Kenney Furniture'ın CC0 klavye, monitör ve kahve makinesi ağları kodla çizilmiş ürün modellerinin yerine kullanılıyor; ölçekleme, pivot ve lisans manifestte. Üç modelin raf sınırı testi var. Tam sahne üstü görsel kontrol bekliyor.
25. **Işıklandırma ayrıntıları (#26).** AGX ton eşleme, gökyüzü ortam ışığı, SSAO/SSIL, parıltı ve gölge mesafesi/kamera yakınlaştırma ayarı; ayrıca düşük kalite seçeneğinde gölgeler ve ekran alanı efektleri azaltılıyor. Depo lambaları gölgesiz yerel ışık kullanıyor. Sahne yapısı kontrolünde 19 görünür ışık ve ortam ışığı bulundu, yapısal hata yok; düşük kalite kare hızı ve sahne görünümü elle ölçülmeli.
26. **Araç çıkarken sağ/sol dönüş (#27) ve tünel (#28).** Kamyonlar ortak iş kuyruğunda tek tek çalışıyor; sevkiyat sonrası dönüş yönü sırayla sağ/sol seçiliyor ve iki yol ucundaki tünellere kadar sürüyor. Tünel ağızları/yol içi görselleri eklendi. Başsız testler geçti; araç modelinin sahnede tünel açıklığından geçişi elle görsel kontrol bekliyor.
27. **Genel oyun testi (#30).** Otomatik taraf için 30 günlük üç tohumlu iyi/dikkatsiz simülasyon ve çekirdek sistem testleri tamamlandı; ölçüm özeti aşağıda. Bu, işlevlerin sahne ve arayüzde elle oynandığını doğrulamaz. Yeni kayıttan başlayıp sahne üstünde siparişten sevkiyata, tedarik, çalışan/otomasyon, yatırım, kayıt/yükleme ve gün geçişini kontrol etme adımı görsel erişimle tamamlanmalı.

## Uygulama notları ve bağımlılıklar

- Faz 1 tamamlanmadan yeni robot/şarj/yükseltme özelliklerine başlanmamalı; bunlar güvenilir iş sahipliği, rota ve araç koordinasyonuna bağlı.
- Depo genişletme, yeni kargo firması ve stand kapasitesi kaydetme/yükleme şemasını etkiler; her biri için eski kayıt varsayılanları belirlenmeli.
- Fiyatlama, reklam, kampanya ve ürün çıkarma aynı talep/gelir modeline dokunur; ayrı ayrı değil ortak ekonomi modeli altında tasarlanmalı.
- Her madde tamamlandığında Excel'deki durum alanı güncellenebilir; bu plan dosyası Excel'in yerine durum takibi yapmıyor.
- Bu doküman planlama çıktısıdır; henüz uygulama maddelerinin tamamlandığı veya test edildiği anlamına gelmez.

## Bu güncellemede başlanan işler

- #19 reklam planlarının veri tanımları, satın alma, süre, sipariş sıklığı etkisi ve yönetim sekmesi eklendi. Gün sonu raporu ve kayıt/yükleme dahil; sayısal denge ölçümü ayrıca yapılacak.
- #20 iki seviye kilitli ek depo bölgesi ve ek raf konumları tanımlandı. Satın alma güncel bina zeminini/duvarlarını/kamerayı yeniliyor; eski salon kayıtları yüklenirken kilitli bölgeler ekleniyor.
- #21 robot enerjisi ve satın alınabilir şarj istasyonu eklendi; enerji tükendiğinde robotun işi ve sipariş sahipliği korunuyor.
- #22 üç kademeli paketleme yükseltmesi eklendi. Her kademe paketleme robotu ve çalışanlarda ortak süre hesabını kısaltıyor, oyuncunun el arabası kapasitesini artırıyor; yatırımlar ve kayıtlar güncelleniyor.
- Son denge ölçümü (15 gün, tohum 1–3; reklam/kampanya/çalışan/şarj sistemleri etkin): iyi bot 674 teslimatın 0'ını geciktirdi, 3/30 hedef kaçtı; son seviyeler 8, 8, 7, en düşük kasalar −101, −9, −34 ve toplam 3 borçlu gün. Dikkatsiz bot 473 teslimatın 145'ini (%30,7) geciktirdi; zamanında hedefi 11/30, kazanç hedefi 19/30, gecikmesiz hedefi 0/30; en düşük kasalar −48, −79, −116 ve 4 borçlu gün. İki profilde de kurtarma tedariki gerekmedi.
- Son kontrol: 120 test / 4.220 doğrulama geçti; sahne başsız başlangıç kontrolünde GDScript hatası üretmedi. Windows kurulum dosyası yeniden derlendi.

- Robot A* rotası ve daha kısa toplama/paketleme süreleri (#1–2); otomasyon önkoşulunun açıklaması (#3).
- Sipariş/sepet sahipliğini koruma (#5), araçları ortak kuyruğa alma (#7), raf yuvalarını 17'ye çıkarma (#4).
- Sipariş panelini gizleme/açma, panel kapalıyken seçili siparişi hazırlama ve hareket sırasındaki dünya tıklamalarını kuyruğa alma (#22–24).
- Üst barda depo adı/seviye aralığını açma ve raf ürün modellerini büyütme (#8–9); memnuniyeti sıfırdan başlatma ve başlangıç sipariş temposu/hedef/XP değerlerini yavaşlatma (#15–16).
- Robot tur süresini rota uzunluğuna bağlama (#2); raf yanındaki boş karodan seçim ve yürüyüş sırasında yinelenen tıklamaları birleştirme (#10–11, #24).
- Sipariş paneli gizliyken sipariş değiştirme ve masaya yürüme kontrolleri (#22–23); otomasyon sırası ve güncel robot açıklamaları (#3).
- Windows oyunu ve Inno Setup kurulum dosyası `tools/build_release.ps1 -SkipTests` ile üretildi; bu derlemede otomatik test paketi çalıştırılmadı.
- Denge simülasyonu (15 gün, tohum 1–3): iyi botta geç teslim 0/628, ★5'e ulaşma 9. gün civarı, seviye 7'de bitiş, en düşük kasa -117, 1 borçlu gün/45 ve tedarikçi kurtarması yok. Hedef tutma: zamanında 30/30, kazanç 28/30, gecikmesiz 30/30.
- Dikkatsiz profil (%30 gecikme): 140/457 teslimat geç (%31); ★ 0–0,15 civarına indi, seviye 5'te kaldı, en düşük kasa -125, toplam 5 borçlu gün/45, kurtarma yok. Hedef tutma: zamanında 10/30, kazanç 18/30, gecikmesiz 0/30.
- Öneri: `rep_interval_at_zero` için 1,3 düşük memnuniyette sipariş baskısını yeterince azaltmıyor; 1,5–1,6 aralığını yeniden dene. İyi profilde bahşiş gelirin %6,4–7,2'si olduğundan `tip_mid/high` şimdilik korunabilir. Hedefler ile %5 borç faizi profilleri ayırıyor; kira ve ürün fiyatlarının etkisini ayırmak için daha uzun/izole ölçüm gerekli. XP eşikleri iyi botu 15 günde seviye 7'de tutuyor; şimdilik koru.
- Değişiklikler kodlandı; bu turda otomatik test veya sahne üzerinden elle oynama yapılmadı. Excel'deki Devam Ediyor durumu bu yüzden henüz Bitti'ye çevrilmedi.
- Devam ölçümü (30 gün, tohum 1–3): iyi bot 1.432 teslimatın hiçbirini geciktirmedi; seviye 10'a 24–25. günlerde ulaştı, üç tohumda da ★5 oldu, en düşük kasa -101 ve toplam 3 borçlu gün gördü; tedarikçi kurtarması gerekmedi. Hedef tutma: zamanında 59/60, kazanç 58/60, gecikmesiz 60/60. Son gün kasaları ₺64.560–₺75.716 aralığında.
- Aynı ölçümde dikkatsiz bot 1.057 teslimatın 186'sını geciktirdi (%17,6); bir tohumda ★4,60, diğer ikisinde ★5'e çıktı; seviye 8'de kaldı, en düşük kasa -147, toplam 5 borçlu gün ve kurtarma yok. Hedef tutma: zamanında 30/60, kazanç 41/60, gecikmesiz 21/60. Son gün kasaları ₺3.175–₺26.039 aralığında. İyi/dikkatsiz profil ayrımı belirgin; iyi profilin kasası hızla büyüdüğü için reklam, ödül, bahşiş ve yatırım geri dönüşü daha uzun ekonomi ölçümünde ayrıca sınanmalı; değerleri bu ölçümle değiştirmedim.
- Dönüş/tünel ve tedarik rampasını ayırma uygulamasıyla son kontrol: 131 test, 4.281 doğrulama geçti. Kenney ürün modelleri de paket içinde; Inno Setup derlemesi başarılı ve kurulum imzasız. Tünel, tedarik kapısı ve ürün modellerinin sahne içi görsel kontrolü bekliyor.
- Elle paketleme ekranı ortak `packing_minutes()` süresini kullanmaya başladı; süre çubuğu/kalan dakika gösterimi var ve makine otomasyonu kutu seçiminde mevcut anlık gönderimini sürdürüyor. Arayüz testi süre dolmadan gönderimin engellendiğini ve tamamlandığında banda gittiğini doğruluyor. Dolu rafı boşaltma, adetleri kaybetmeden mal kabule aktarır; rafı yeniden atamaya açar ve stok testi toplam adedin korunduğunu doğrular. Test paketi 127 test/4.266 doğrulama; tam GDScript derleme kontrolü 85/85 geçti.
- Paketleme süresine `packer_minutes_per_extra_unit` verisi eklendi. Dört adetlik sipariş temel altı dakikaya iki dakika ekliyor; makineler ve yükseltme indirimi aynı ortak hesapta. Oyuncu, çalışan ve robot için süre testleri var. Yeni değerle 15 günlük üç tohum: iyi bot 674 teslimatta 0 gecikme ve 30/30 gecikmesiz hedef; dikkatsiz bot 473 teslimatın 145'inde geç kaldı (%30,7) ve gecikmesiz hedefi 0/30 tuttu. Önceki 15 günlük davranışla uyumlu; başka ekonomi değerini değiştirmedim.
- Ürün fiyat önerisi stok+yoldaki tedarik oranını izliyor; yüksek stokta fiyatı düşürür, düşük stokta artırır ve maliyet tabanlı %30 brüt marj eşiğini aşmaz. Otomatik uygulama yapmaz. Test paketi 131 test/4.281 doğrulama.
- Dar pencere desteği: seviye penceresi ekran genişliğine göre 280–460 px aralığında boyutlanıyor; uzun bildirim metni 240–760 px aralığında satır kırıyor. Test paketi 131 test/4.281 doğrulama geçti. Çözünürlüklerde görsel elle kontrolü hâlâ gerekli.
