# Kargola yapılacaklar planı

Bu plan, `oyun_yapilacaklar (1).xlsx` dosyasındaki 30 maddeyi mevcut proje yapısıyla eşleştirip uygulanma sırasına koyar. Excel'deki öncelik alanları plan önerisine göre doldurulmuştur; oyun değişikliklerine başlanan maddeler güncel kopyada “Devam Ediyor” olarak işaretlenmiştir. Dosyanın içindeki “listeye madde ekle” ve sarı sütunları doldur notları çalışma kitabının kullanım yönergesidir; proje talimatı olarak alınmamıştır.

## Öncelik sırası

Önce depo akışını ve robotları güvenilir hale getir; ardından arayüz ve ekonomik döngüyü iyileştir; sonra yeni yönetim sistemleri ve görsel cilaya geç. Her faz bittiğinde kayıt yükleme, gün geçişi ve en az bir sipariş döngüsü tekrar gözden geçirilsin.

## Faz 1 — Çekirdek hata ve robot akışı (P0)

1. **Robot rafların içinden geçiyor (#1).** Robotun görseli `WarehouseGrid.find_path` yol hücrelerinden ilerleyecek şekilde güncellendi. Rota hücre hücre kurulur, raf/engel içinden doğrusal kestirme yapmaz. Sahne üzerinde görsel doğrulama henüz yapılmadı.
2. **Robot çok yavaş (#2).** Toplayıcı ve mal kabul robotlarının süresine A* rota mesafesi eklendi; iki siparişlik turda temel iş süresi de artıyor. Paketleme süresi hâlâ sabit (`packer_minutes`); yükseltme/ürün miktarına bağlı hızlandırma ve sahnede süre doğrulaması kaldı.
3. **İkinci robot alınamıyor (#3).** Satın alma, `Automation.can_buy` içinde bant makinesi → etiket makinesi → toplayıcı → paketleyici sırasına bağlı. Önce mağaza mesajı ve kilit açıklamasını netleştir; istenen ikinci robotun bu zincir nedeniyle mi kilitlendiğini doğrula. Tasarım gereği sıra korunacaksa arayüzde açık gereksinim ve kalan maliyet göster; değilse robot önkoşullarını makine önkoşullarından ayır.
4. **Otomasyon açılınca oyun tıkanıyor (#5) ve çoklu iş (#6).** Robot toplayıcı, oyuncunun `active_order_id` siparişini bilerek atlıyor; oyuncu da tek aktif sipariş/sepet üzerinden çalışıyor. Sipariş sahipliğini açık hale getir, iptal/yarım bırakma ve stok bekleme geçişlerini kapsa; oyuncu ile robotun aynı siparişi sahiplenmesini önle. Çoklu iş hedefini, bir siparişin raflarını tek turda toplama ve/veya birden çok siparişi sıraya alma şeklinde netleştirip arayüzle birlikte uygula. Otomasyon varken de oyuncunun başka siparişte çalışabildiğini, paketleyicinin işleri sırayla aldığını ve ilerlemenin kilitlenmediğini doğrula.
5. **Araçlar çakışıyor (#7).** Tedarik aracı için ayrı bekleme zamanlayıcısı mevcut; kargo araçlarının ve görsel tünel/kapı hareketlerinin ortak trafik düzeni ayrıca ele alınmalı. Araçlara ortak yol/kapı rezervasyonu ve sıraya alma ekle; aynı anda gelişen kargo ve tedarik araçlarının üst üste binmediğini doğrula.

## Faz 2 — Erişilebilir depo ve okunaklı arayüz (P1)

6. **Açılan ürünlere raf yetmiyor (#4).** Depo başlangıçta 12 sabit raf yeriyle geliyor; bu güncellemede toplam yer 17'ye çıkarıldı. Yeni yerleşimleri ve ileride ürün sayısı artarsa kapasitenin nasıl büyüyeceğini doğrula; ayrıca rafların yeniden ürün atamasını ve stoğu güvenle boşaltma akışını netleştir.
7. **Seviye/isim metni çakışıyor (#8).** Üst çubuk ve seviye bildirimi bileşenlerinin dar pencere ve uzun depo/oyuncu adlarında çakışmasını gider. Metin ölçekleme, satır kırma ve farklı çözünürlüklerle kontrol et.
8. **Raf ürünleri küçük (#9).** Raf üstü ürün görsellerini büyüt; kamera uzaklığı ve raf doluluğunda birbirini örtmemesini, ürün türlerinin ayırt edilebilir kalmasını sağla.
9. **Rafa tıklama doğrudan çalışsın (#10).** Dünya tıklamasını nesne kimliğine eşleştir; rafın boş hücresine tıklamayı da aynı raf seçimi olarak algıla. Raf seçme, stok gösterme ve oyuncuyu erişim hücresine gönderme akışını tek davranışta birleştir.
10. **Sipariş paneli açılıp kapansın (#22), kapalıyken sipariş hazırlansın (#23).** Panel aç/kapa düğmesi var. Panel gizliyken açık sipariş sayısı, sıradaki siparişi seçme ve masaya gitme için sabit kontroller eklendi. Sahne üzerinde görsel/etkileşim doğrulaması bekliyor.
11. **Sipariş toplarken birden fazla tıklama (#24).** Hareket sürerken gelen raf hedeflerini kaybetmeden sıraya al; aynı rafın tekrarlı tıklamasını çoğaltma. Sıra iptali ve etkileşim geri bildirimi ekle.

## Faz 3 — Ekonomi ve işletme araçları (P1/P2)

12. **Ekonomi ve başlangıç temposu (#15).** `tools/balance_sim.gd` ile farklı tohumlarda ilk 15–30 günü ölç. Sipariş aralığı, ürün maliyet/fiyatı, kira, hedefler, seviye XP ve tedarik maliyetlerini birlikte ayarla. Başlangıçta sipariş kuyruğu yönetilebilir olmalı; iyi oyuncu büyümeli, geciken oyuncu da toparlanma şansı bulmalı. İlk ölçüm eklendi; aşağıdaki bulgulara göre ayar önerileri var, değerler bu ölçüm için değiştirilmedi.
13. **Memnuniyet sıfırdan başlasın (#16).** `star_start` 0 olarak ayarlı; yükleyici yıldız değerini kayıttan okuduğu için eski kayıtların puanı korunuyor. Üç tohum iyi bot ölçümünde puan ortalama 9. günde 5'e ulaştı; dikkatsiz profilde düşük kaldı. İlk 15 gün ölçüldü, uzun dönem dengesi açık.
14. **Çalışan alımı (#17).** Çalışanlar sekmesi, günlük aday listesi, beceri/maaş, işe alım bedeli, toplayıcı/paketleyici/boşta rolü, otomatik görev dağıtımı, iş ilerlemesi, ustalık ve günlük maaş eklendi. Çalışanlar, adaylar ve süren işler kayda yazılıyor; kayıt yüklemede çalışan sipariş sahipliği korunuyor. Sahnede doğrulama bekliyor.
15. **Yatırım giderini anlaşılır yap (#18).** Günlük raporda yatırım ayrı gider kalemi olarak kasadan düşen yatırım toplamına bağlanmıştı; çalışan işe alım bedeli de yatırım hanesine ekleniyor. Günlük maaş gideri ayrıca gösteriliyor. Rapor neti bu kalemleri bir kez sayıyor.
16. **Ürün fiyatlama (#19).** Stok ekranına birim satış fiyatı, maliyet/marj ve ±%5 fiyat düğmeleri eklendi; fiyat ürün katalog değerinin %50–200 aralığında. Yeni sipariş fiyatı siparişe sabitleniyor, ürün pahalılaştıkça talep ağırlığı azalıyor; kayıt/yükleme fiyatları saklıyor. Otomatik fiyatlama önerisi ve sahne üzerinden kontrol kaldı.
17. **Dördüncü firma: oyuncunun kargosu (#20).** Kargola Kendi Kargom firması seviye 3'te açılır; ayrı rampası, alım saatleri, rampa kapasitesi ve indirimli kurye çağrısı var. Rampa yeri için eski kayıtlardaki mal kabulü taşınarak uyumluluk sağlandı. Ücret dengesi ve sahnede araç akışı kontrolü bekliyor.
18. **Kara Cuma ve sezon kampanyaları (#21).** Takvim verisiyle Kara Cuma ve Yılbaşı dönemleri eklendi. Etkinlik süresince sipariş aralığı kısalıyor, sipariş fiyatları indirimli sabitleniyor; başlangıç bildirimi var ve etkinlik durumu takvimden hesaplandığı için kayıt/yükleme ve gün geçişiyle sürüyor. Dengesi test edilecek.
19. **Pazarlama, reklam, ürün çıkarma (#29).** Üç özelliği ayrı kararlar olarak tasarla: reklam bütçesi ve talep, yeni ürün açma/tedarik/raf gereksinimi, kampanyayla etkileşim. Her seçeneğin maliyeti ve ölçülebilir sonucu ekonomi simülatöründe görülebilsin.

## Faz 4 — Depo ve otomasyon genişletmeleri (P2)

20. **Depo genişletme (#11).** `WarehouseGrid` bölge açmayı destekliyor ancak `game_data.json` içindeki `zones` boş. Satın alınabilir genişleme alanları, seviye/fiyat koşulları, yeni raf yerleri ve kayıt uyumluluğu ekle.
21. **Robot şarjı (#12).** Robot başına 100 birimlik enerji eklendi; çalışırken azalıyor, boşta doluyor. Satın alınan istasyon bekleme alanı yanına yerleşiyor ve şarj hızını artırıyor. Pil bittiğinde işin kalan süresi ve sipariş sahipliği korunuyor. İstasyon yeri sabit ve tek robot kapasitelidir; görsel/sahne kontrolü bekliyor.
22. **Paketleme sistemi yükseltmeleri (#13).** Yönetim ekranından üç seviyeli yatırım alınıyor; her seviye çalışan ve robot için aynı paketleme süresi hesabını kullanıyor ve oyuncunun el arabası kapasitesini artırıyor. Kayıt/yükleme, gider raporu ve seviye sınırı eklendi. El ile paketleme ekranında iş süresi ayrı modellenmiyor.
23. **Stand/rampa yerleri (#14).** Depo yönetiminde her firma rampası için seviye koşullu, üç kademeli kapasite yatırımı var; her kademe dört paket daha tutuyor ve maliyeti günün yatırım giderine yazılıyor. Kapasite ve alım saati rampadaki tabelada gösteriliyor; sahne üzerinden ölçüm bekliyor.

## Faz 5 — Görsel sunum ve tam oyun turu (P2/P3)

24. **Daha gerçekçi modeller (#25).** Önce depo/raf/araç ölçek ve malzeme standardını belirle; mevcut düşük poligonlu görsel dille tutarlı modelleri parça parça yenile. Performans ve okunabilirliği koru.
25. **Işıklandırma ayrıntıları (#26).** Depo ana ışığı, raf/çalışma alanı vurgusu, dış ortam ve gölge kalitesini birlikte ele al; düşük kalite ayarında kare hızını koru.
26. **Araç çıkarken sağ/sol dönüş (#27) ve tünel (#28).** Ortak trafik fazında belirlenen yol planına göre araçların depodan rastgele değil, çakışmasız ve görsel olarak tutarlı bir güzergâhta çıkmasını sağla; dış kapı ve tünel animasyonunu bu güzergâha bağla.
27. **Genel oyun testi (#30).** Son aşamada yeni kayıtla başlayıp ekonomi ve içerik ilerleyişinin izin verdiği en ileri seviyeye kadar oynanır. Sipariş alma, toplama, paketleme, sevkiyat, tedarik, hedefler, çalışanlar, otomasyon, yatırım, kayıt/yükleme ve yeni gün akışları kontrol edilir. Bulunan hatalar ayrı maddelere dönüştürülür; simülatör ekonomiyi tekrarlanabilir şekilde kontrol eder, sahne/arayüz için elle oynanış kontrolü yapılır.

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
