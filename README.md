# Modern1218

Yapimci: **4nn0y3dd**

iOS 12 jailbreak tweak:
- Spotlight (ana ekranda asagi cekince) bounce / yaylanma efekti
  (arka plan sabit kalir, sadece icerik kuculup yaylanir)
- iOS 16 tarzi kilit ekrani saat ozellestirmesi (yazi tipi, renk, boyut, tarih ustte)
- iOS 16 tarzi kilit ekrani widget'lari (saat altinda sira + tarih yaninda satir ici widget)

Ayarlar -> Modern1218 uzerinden her sey ayarlanabilir.

## Kilit ekrani widget'lari
- Yerlesimler: 4 kucuk, 2 genis, 1 genis + 2 kucuk, 2 kucuk + 1 genis
- Widget'lar: Pil, Tarih, Hava Durumu, Sonraki Alarm, Muzik, Depolama, Dunya Saati, Yil Ilerlemesi, Ozel Metin
- Satir ici widget: tarihin yaninda tek satirlik widget (iOS 16'daki gibi)
- **Duzenleme:** kilit ekraninda saate ya da widget'lara **uzun bas** -> duzenleme ekrani acilir.
  Bir yuvaya dokun, asagidan widget sec, "Bitti". Ayni seyler Ayarlar -> Modern1218'da da var.
- Hava durumu Open-Meteo'dan (anahtarsiz) cekilir; sehri Ayarlar'dan yaz.

## 3.4.4 degisiklikleri
- **AOD / kilitliyken saat ince + beyaz** (Ayarlar -> "AOD / Kilitliyken Saat Ince + Beyaz", varsayilan acik):
  ekran kilitlenince (hasBlankedScreen=1) saat Thin'e incelir ve beyaz olur; ekran uyaninca (=0) once orijinal
  renk geri gelir, sonra ince halden ayardaki kalinliga kalinlasir. Baska bir AOD tweaki kullaniliyorsa onunla
  calisir (kilit ekrani gorunur kaldigi icin). Kendi sahte AOD'umuzla baska AOD tweakini ayni anda ACMA.
- Kendi AOD ekranindaki saat/tarih artik tam beyaz.

## 4.6.1
- "+" artik donmuyor: URL acma arka plan kuyrugunda (log: ana kanalda ~11 sn takiliyordu).
- CC boyutu gercek modul sinirlarina gore hesaplanir (ekrana sigar, saga tasmaz); log'a U/s/tx/ty yazilir.
- Baglanti sayfasi gercek: Wi-Fi / Bluetooth / Ucak modu acip kapatir (durum rengi), Hucresel ayarlari acar.
- Medya paneli: ses cubugu (MPVolumeView), daha koyu cam.

## 4.6.0
- Kontrol Merkezi: moduller buyutuldu (ekran genisliginin ~%90'i) ve gercek ekran konumuna gore uste alindi; sunum animasyonu bitince yeniden yerlestirilir.
- Duzenleme modu: bir module uzun bas -> moduller titrer, surukle, ayni boyuttaki modulun uzerine birak -> yer degistirir. Ust ortada "Reset Layout | Done". Sira /var/mobile/Library/Modern1218-ccorder.plist dosyasinda saklanir.

## 4.5.0
- Kontrol Merkezi yan seridi artik uygulama acmiyor, sayfa degistiriyor (ccock18 gibi): kalp = kontroller, nota = medya paneli (MediaRemote: baslik, sanatci, kapak, ilerleme, onceki/oynat-duraklat/sonraki), ucuncu = baglanti sayfasi (Wi-Fi / Bluetooth / Hucresel / CC ayarlari kisayollari). Sayfa gecisleri solma animasyonlu; CC her acildiginda ilk sayfaya doner.

## 4.4.7
- Kontrol Merkezi: boyut %88; ust ikonlar kenardan ayrildi; yan serit daha kucuk ve kenarda; dugmeler ek olarak ana gorunumdeki dokunma jestiyle de tetiklenir (dokunus yutulursa).

## 4.4.6
- Kontrol Merkezi boyutu/konumu iPhone SE iOS 18 referansina gore: %76, ust kenar ~110pt, serit icerige yakin.

## 4.4.5
- Kontrol Merkezi: referansa gore arka plansiz ince cizgi simgeler (sol ust +, sag ust guc, sag kenarda kalp/muzik/ev/baglanti seridi); icerik ortalandi ve daha yukari alindi; dugmeler Muzik/Ev/Wi-Fi/Ayarlar'i LSApplicationWorkspace ile acar; kapatma birden fazla yontem dener ve log'a yazar.

## 4.4.4
- Kontrol Merkezi: acilista icerigin asagidan ziplamasi duzeltildi (sistemin kaydirma animasyonuna dokunulmuyor, donusum sadece modul kolleksiyonuna).
- Ust kose "+" (Ayarlar > Kontrol Merkezi'ni acar) ve kapat dugmesi; sag kenarda Muzik / Ev / Wi-Fi kisayol seridi.

## 4.4.3
- Kontrol Merkezi (log'a gore): materyal gorunumu olmayan kutular artik kendisi yuvarlaniyor; icerik %88 kucultulup uste tasiniyor; ok/kaydirma konumu log'a yaziliyor.

## 4.4.2
- Kontrol Merkezi: sinif adina bagimli olmayan yedek ok (SBControlCenterWindow/CCUI penceresi tespit edilince eklenir) + log.

## 4.4.1
- Kilit ekranina uzun basinca iOS 16 gibi: once kucuk kilit ekrani karti + "Ozellestir" dugmesi, dugmeye basinca duzenleme paneli. Duvar kagidi degistirme yok.
- Kontrol Merkezi: ControlCenterUI cercevesi de yukleniyor (iOS 12'de CC siniflari orada).

## 4.4.0
- Kontrol Merkezi teshisi: /var/mobile/Library/Modern1218-log.txt dosyasina sinif listesi ve gorunum agaci yazilir.
- Klasor acma animasyonu yeniden yazildi: blur efekti animasyonlanir, tek yay hareketi, kitaplik alpha animasyonu yok.
- Kilit ekrani duzenleyicide "Saat Stili" kadranlari (Classic, Slim, Rounded, Editorial, Compact, Mono, Sunset, Ocean). Duvar kagidi degistirme yok.

## 4.3.0
- Uygulama Kitapligi arama cubugu: tint rengi secilebilir (otomatik/beyaz/siyah/renkler) + yogunluk ayari; kose yuvarlakligi 19'a kadar (hap).
- Kilit ekrani duzenleme paneli iOS 18 gorunumunde: sola yasli baslik, beyaz "Done" hapi, yazi tipi kutulari, renk daireleri (secili olanda halka), beyaz vurgular.

## 4.2.0 (ekran kaydindan olculen Uygulama Kitapligi animasyonlari)
- **Kategori acilisi:** kart/popup yok. Tam ekran bulanik sayfa, solda buyuk beyaz baslik, 4 sutunluk ikon izgarasi + etiketler.
  Ikonlar kartin icindeki yerlerinden (buyukler kendi yerinden, kucuk kumedekiler kumeden) yay hareketiyle ucup yerine oturur (~0.5 sn),
  kitaplik ~0.3 sn'de solar. Kapanista ikonlar karta geri toplanir, kitaplik geri gelir. Bos yere dokununca kapanir.
- **Uygulama acilisi:** videodaki sagdan kayan gecis Apple'in kendi animasyonuydu; kendi paneli kaldirildi, kitaplik sistemin
  animasyonunun altinda kalir ve uygulama acildiktan sonra sessizce kaldirilir.

## 4.1.1
- **Batarya (iOS 16):** durum cubugunda iki batarya cikmasi duzeltildi (sistemin ikonu gizlenemiyordu, gizli/yedek cubuklara da ikinci ikon ciziliyordu). Rakam artik dolu kisimda zit renk, bos kisimda cerceve renginde.
- **Kontrol Merkezi:** sinif adlari tahmin yerine bulunuyor, framework gec yuklenirse sonradan kuruluyor. Console: `Kontrol Merkezi kutu hook'u kuruldu`, `CC kutusu: ...`, `CC ekrani: ...`, `CC siniflari (...)`.
- **Kitaplik tint:** tint artik blur sinifina degil, ustune konan renk katmanina uygulaniyor (kart, arka plan, popup). Arama cubugu da bulanik + tint'li.

## 4.1.0
- **iOS 18 Kontrol Merkezi** (Ayarlar > "iOS 18 Control Center", Respring): kucuk kutular daire/hap, buyuk kutular daha yuvarlak,
  ustte kapatma oku (dokununca kapanir), kutulara dokununca hafif titresim.
  Console: `CCUIModularControlCenterOverlayViewController bulunamadi` yazarsa ok eklenemedi; `kapatma metodu bulunamadi` yazarsa ok var ama kapatmiyor.
- **Dil tamamlandi:** Ayarlar sayfasi ve kilit ekrani duzenleme ekrani (widget adlari, hava durumu, pil vb.) tum 12 dilde.
- build.yml: repoya zip ya da acilmis klasor olarak yuklense de derler.

## 4.0.0 - Modern1218
- **Isim:** Modern1216 -> **Modern1218** (paket: com.4nn0y3dd.modern1218). Eski surumu kaldirip yenisini kur; ayarlar sifirlanir.
- **Dil:** Ayarlar > Language. Varsayilan English. Turkce, Espanol, Francais, Deutsch, Portugues, Russkij, Arabic, Chinese (Simplified),
  Japanese, Korean, Italiano. App Library (kategori adlari, arama, Iptal vb.) tum dillerde; Ayarlar sayfasi Ingilizce + Turkce tam,
  diger dillerde birkac ana baslik (kalanlar Ingilizce gorunur). Ceviriler: `layout/Library/Modern1218/Lang/<dil>.strings`
  ("English metin" = "ceviri"; yeni dil eklemek icin yeni bir .strings dosyasi + Root.plist'teki Language listesine kod ekle).
- **App Library gorunumu (Ayarlar):** bulaniklik yaricapi, beyaz/siyah tint, kart tint, arama cubugu kose yuvarlakligi ve opakligi,
  acik duvar kagidinda yazi rengini uyarlama.
- **App Library:** arka plan artik sabit, kaydirdikca bulaniklasir; ana ekran ikonlari parmakla 1:1 sola kayar (gercek sayfa hissi);
  kategori adlari ortali; acik duvar kagidinda yazilar koyulasir; uygulama acilisi ikondan buyuyen uygulama penceresi.
- **Spotlight:** her acilista asagi inme hatasi duzeltildi (Spotlight'in kendi transform'una artik dokunulmuyor).
- **iOS 16 batarya (Neptune / X cubugu gerekmeden):** durum cubugu ogesi gizlenip yerine kendi batarya ikonumuz cizilir.

## 3.8.0 degisiklikleri
- **Kitaplik arka plani:** siyah/beyaz tint kaldirildi; renk kaymasiz canli bulaniklik (iOS 14 gibi). Ozel bulaniklik
  sinifi (`_UICustomBlurEffect`) yoksa duz "Regular" bulaniklik kullanilir.
- **Arama cubugu:** ortada buyutec + "Uygulama Kitapligi" yazisi; dokununca solda buyutec + yazi, liste yumusakca acilir.
- **Animasyonlar:** ikona basinca kuculur/soluklasir; uygulama acilirken ikon tikladigin yerden buyuyerek ekrani kaplar
  ve kitaplik solar; kategori karti tikladigin kartin icinden buyuyerek acilir, ikonlar sirayla belirir; arama/liste gecisi
  yumusak; liste satirlari basinca soluklasir.
- **Acma hareketi:** artik son sayfada ekranin HERHANGI bir yerinden sola kaydirmak yeterli (kenardan baslamak sart degil).
  Ikon duzenleme modunda ya da acik klasorde karismaz.
- **iOS 16 batarya (ana tuslu cihazlar):** eski durum cubugunda ikon resim olarak cizildigi icin batarya resmini kendimiz
  ciziyoruz: yuzde rakami ikonun icinden "oyulmus", sarj olurken yesil, dusuk guc modunda sari, %20 alti kirmizi.
  Sistemin yanindaki "%87" yazisi otomatik gizlenir. Console: `eski durum cubugu batarya hook'u kuruldu`.

## 3.7.0 degisiklikleri (Uygulama Kitapligi gercekci gorunum)
- **Arka plan:** duvar kagidi gorseli yerine canli bulaniklik; kitaplik acikken ana ekran ikonlari, dock ve sayfa noktalari
  gizlenir (kapaninca geri gelir), boylece arkada sadece bulanik duvar kagidi gorunur (duz siyah arka plan sorunu cozuldu).
- **Etkilesimli acilis:** sag kenardan sola surukleyince kitaplik parmagi takip eder, ana ekran solar; yeterince
  surukleyince ya da hizli firlatinca acilir, yoksa geri doner.
- **Sayfa noktalari:** sahte "Ana Ekran" dugmesi kaldirildi; iOS 14'teki gibi alttaki noktalar (son nokta = kitaplik).
  Geri donmek icin saga kaydir ya da ana tus.
- **Asagi cekince A-Z liste:** kitapligi asagi cekip birakinca arama + alfabetik liste acilir.
- **Etiketler:** kategori adlari kartin altinda soldan hizali; Turkce iOS 14 adlari ("Yardimci Programlar", "Yaraticilik" eklendi).

## 3.6.2 degisiklikleri
- **Uygulama Kitapligi iOS 14 gorunumune yaklasti:** ana ekran duvar kagidi (bulunabilirse) guclu bulaniklikla arka plan
  olur, alttaki ikonlar tamamen gizlenir; ust sirada "Oneriler" ve "Son Eklenenler" kartlari (4 buyuk ikon);
  kartlar yari saydam buzlu plaka + opak ikonlar; arama cubugu ortalanmis vektor buyutecli yer tutucu;
  arama listesi A-Z bolumlu ve sag kenarda harf dizini; "Ana Ekran" dugmesi daha silik.
  Duvar kagidi bulunamazsa koyu duz arka plan kullanilir (Console'da ek bir satir yok).

## 3.6.1 degisiklikleri
- **Safe Mode duzeltmesi (en olasi neden):** Uygulama Kitapligi, SpringBoard daha acilirken `SBIconController`'a
  dokunuyordu (erken olusturma / view yukleme -> cokme). Artik 15 sn bekler, yalnizca controller ve view'i zaten
  varsa kullanir.
- **Cokme kesici:** SpringBoard acilisi 45 sn icinde tamamlanmazsa (cokme), bir sonraki acilista riskli ozellikler
  (Uygulama Kitapligi, Kontrol Merkezi, Dock, Spotlight cubugu, klavye titresimi, AOD saat stili, saat dokunma,
  iOS 16 batarya) Ayarlar'da otomatik KAPATILIR. Console: `onceki acilis tamamlanmadi`.
- Cokme devam ederse log: `/var/mobile/Library/Logs/CrashReporter/` icindeki `SpringBoard-...ips` dosyasini gonder.

## 3.6.0 degisiklikleri
- **Uygulama Kitapligi (iOS 14):** son ana ekran sayfasindayken ekranin SAG KENARINDAN sola kaydir. Uygulamalar
  kategorilere ayrilir (Sosyal, Yardimci Araclar, Uretkenlik, Eglence, Seyahat, Alisveris, Saglik, Bilgi, Oyunlar, Diger);
  her kart 3 buyuk ikon + 4'luk mini kume; karta / kumeye dokunca kategori acilir, ustte arama (alfabetik liste).
  Kapatmak: "Ana Ekran" dugmesi, saga kaydirma ya da ana tus. Ayarlar -> "Uygulama Kitapligi" (Respring).
  Console: `Uygulama Kitapligi hareketi kuruldu`. Ana ekran penceresi bulunamazsa `ana ekran penceresi bulunamadi` yazar.
- **Kilitlenince beyaz kalma hatasi:** AOD'dan cikinca saat artik AOD oncesindeki GERCEK rengine doner
  (eskiden AOD sirasinda yakalanan beyaz renk geri veriliyordu).
- **Spotlight asagi kayma:** yedek bounce (viewDidAppear) artik sadece kaydirma hook'u yoksa calisir; Spotlight acilip
  kapaninca tum transform / animasyon kalintilari sifirlanir.

## 3.5.2 degisiklikleri
- **Kilitliyken saat rengi beyaz:** sistem ekran kararirken saat rengini kendi sifirlayabiliyordu; AOD suresince
  stil 0.2 sn'de bir yeniden uygulanir. Renk ayrica `tintColor` ile de cekilir (etiket metni sablon gorsel cizerse).
  Console'da `... setTextColor: desteklemiyor` satiri gorunurse etiket sinifi farklidir, o satiri gonder.

## 3.5.0 degisiklikleri
- **AOD saat stili (LastLook vb. ile uyumlu):** kendi sahte AOD'umuz kaldirildi (baska AOD tweaklariyla cakisiyordu).
  Artik ekran kilitlenince / kararirken saat ince + beyaz olur, uyaninca ince halden kalinlasir. Tetikleyiciler:
  `lockstate` bildirimi, `hasBlankedScreen`, parlaklik metodlari (dusuk parlaklik + kilitli), ana tus, ekrana dokunma.
  Console: `lockstate=`, `hasBlankedScreen=`, `AOD saat stili: ...`, `kalinlik animasyonu: ...`.
- **Spotlight yaylanma geri geldi, bu sefer gercek yay fizigi** (CASpringAnimation): tek kucuk tasma + yumusak yerlesme,
  top gibi salinim yok. "damping" ayari sonum oranini belirler. Varsayilan acik.
- **Kilit ekrani ozellestirme popup:** alttan acilan, yuvarlak kose, tutamacli popup; arkasi hafif kararir, disina dokununca
  ya da asagi surukleyince kapanir. Kilit ekrani yukarida canli gorunur.
- **Yeni:** saate dokununca kalinlik "nefes alir" (Ayarlar'dan kapatilabilir); uyaninca widget'lar saatle birlikte belirginlesir.

## 3.4.3 degisiklikleri
- **Kalinlik animasyonu:** ekran uyanirken animasyon, ekran daha yeni aydinlandigi icin gorunmuyordu. Simdi
  uyanmadan 0.12 sn sonra baslar, beklerken saat ince halde durur (titreme yok), sure 0.5 sn. Hedef kalinlik
  Thin/Ultralight ise saat "nefes alir" (hedeften Regular'a cikip geri doner). Console: `kalinlik animasyonu: ...`.
- **AOD'dan ana tusa basinca sifre ekrani:** `SBHomeHardwareButton` ana tus metodu baglanir; AOD gosterilirken
  (veya uyanisindan sonraki 15 sn icinde) ana tusa basilirsa 0.45 sn sonra `SBLockScreenManager
  unlockUIFromSource:withOptions:` cagrilir (sifre / Touch ID ekrani). Console: `ana tus hook: ...`,
  `AOD: ana tus -> unlockUIFromSource`.

## 3.4.2 degisiklikleri
- **Saat kalinlik animasyonu** yeniden duzeltildi: CADisplayLink yerine 60 Hz zamanlayici (3.4.0'da calisan yontem),
  font onbellegi korundu, animasyon sirasindaki yerlesim kisayolu kaldirildi. Console'da `kalinlik animasyonu: a -> b`
  satiri gorunur; gorunmuyorsa animasyon hic tetiklenmiyordur.
- **AOD bastan yazildi:** acik durum makinesi (acik / sure doldu), uyanma tespiti iki yoldan (parlaklik hook'u +
  `hasBlankedScreen` bildirimi), takili kalirsa 1 sn'lik kontrol AOD'u kapatir, kapanirken yumusak solma,
  **AOD suresi** ayari (varsayilan 5 dk; sonra ekran gercekten kapanir, tekrar AOD acilmaz), 12 saatte AM/PM atilir.

## 3.4.1 degisiklikleri
- **Saat kalinlik animasyonu hizlandi ve yumusadi:** 0.38 sn, CADisplayLink ile 60 fps; fontlar onbellekte
  (eskiden her karede font dosyalari taraniyordu); animasyon sirasinda widget'lar yeniden kurulmuyor.
- **AOD:** `setBacklightFactor:source:` yaninda `_animateBacklightToFactor:duration:source:silently:completion:`
  da baglandi. Console'da (`Modern1218` filtresi) `AOD: ... baglandi` satirlari, `SBBacklightController ...`
  metod listesi ve `hasBlankedScreen=` satirlari gorunur; AOD calismazsa bunlari gonder.

## 3.4.0 degisiklikleri
- **Saat kalinlik animasyonu:** ekran uyaninca / kilit ekrani gorununce saat ince fonttan ayardaki kalinliga
  yavasca kalinlasir (Ayarlar -> "Saat Kalinlik Animasyonu").
- **Sahte AOD (deneysel, varsayilan KAPALI):** ekran kapanirken parlakligi cok dusurup (Ayarlar'dan ayarli)
  siyah zeminde sadece tarih + saat gosterir. `SBBacklightController setBacklightFactor:source:` metodunu
  kullanir; ekran uyanmazsa ya da AOD takilirsa Ayarlar'dan kapat (gerekirse Safe Mode). Pili cok harcar.
- **iOS 16 Dock (acma/kapama):** yuzen, yuvarlak dock. Varsayilan kapali.
- **Kontrol Merkezi** kutulari daha yuvarlak (Respring), **Spotlight arama cubugu** hap seklinde.
- **Klavye titresimi:** tus tiklama sesi metodlarina baglanir (`playKeyClickSound`); Ayarlar > Sesler >
  Klavye Tiklamalari acik olmali. Taptic Engine'i olan cihazlarda (iPhone 7+) calisir.
- Bildirimler alta yasla: kendi animasyonu sirasinda yeniden olcmeyi birakir, animasyon secenekleri duzeltildi.

## 3.3.0 degisiklikleri
- **iOS 16 batarya:** durum cubugundaki batarya ikonunun icinde yuzde rakami (Ayarlar -> "iOS 16 Batarya").
  Sistemin kendi "Pil Yuzdesi" ayarini kapat. `_UIBatteryView` sinifini kullanir; bulunamazsa Console'da
  `_UIBatteryView bulunamadi` yazar. Uygulamalarda da calissin diye filtreye `com.apple.UIKit` eklendi
  (uygulamalarda yalnizca batarya ikonu degisir, diger ozellikler sadece SpringBoard'da calisir).

## 3.2.1 degisiklikleri
- **Alta yasla yeniden yazildi:** artik listenin contentSize'ina degil, listede GORUNEN bildirim yazilarinin
  (UILabel) gercek alt sinirina bakar ve listeyi ekranin altindaki bosluga gore kaydirir. Yeni bildirim gelince
  / yigin acilinca 0.5 sn icinde yeniden hesaplar, kaydirirken karismaz.
- Bulunamazsa Console'a view agaci yazar (`agac ...` satirlari). Sorun giderme icin o satirlari gonder.
  Filtre: `Modern1218`. Beklenen satirlar: `bildirim listesi: ...` ve `alta yasla: yazi=N ...`.

## 3.2.0 degisiklikleri
- Widget arka plani artik **bulanik (blur)**; yazi rengi aciksa koyu, koyuysa acik blur kullanir. Ayarlardan kapatilabilir.
- **Bildirimleri Alta Yasla** artik varsayilan ACIK ve liste view'i scroll view degilse icindeki scroll view'i da arar.
  Console'da `alta yasla: ...` satirina bak: hangi sinifin / kac pt'lik icerigin bulundugunu yazar.
- "Ana Ekrana Basin" (kilidi ac) yazisini gizleme secenegi (Respring gerekir, `SBUICallToActionLabel`).

## 3.1.0 degisiklikleri
- **Spotlight:** birakinca yaylanma artik KAPALI (Ayarlar -> "Birakinca Yaylanma" ile acilabilir).
- **Otomatik renk:** Renk = "Otomatik" iken widget'lar ve satir ici tarih, iOS'un duvar kagidina gore
  sectigi saat rengini (beyaz/siyah/renkli) takip eder. Widget arka plani da ayni renkten uretilir.
- **Saat duzenleme:** kilit ekraninda uzun bas -> ust kisimdaki "Saat" sekmesi: yazi tipi, kalinlik, renk,
  boyut, tarih ustte/altta. Canli onizleme var.
- **"Daha eski bildirim yok" yazisi** artik widget'larla birlikte asagi iner.
- **Bildirimleri Alta Yasla (deneysel):** bildirimler iOS 16 gibi ekranin altina yaslanir. Varsayilan kapali.

## Derleme (GitHub Actions)
1. Repoya push et (`.github` klasoru dahil).
2. Actions -> son calisma -> Artifacts -> `Modern1218-deb`.
3. `.deb` dosyasini kur, respring at.

## Sorun giderme
Console / `idevicesyslog` ile `Modern1218` kelimesini filtrele.
- `bildirim listesi bulunamadi`: widget'larin altindaki bildirimler kaymiyor demektir,
  Ayarlar'dan "Bildirimleri Asagi Kaydir"i kapat ya da dikey konumu ayarla.
- `ipucu view'lari: N`: "daha eski bildirim yok" yazisi bulundu ve kaydirildi. Hic yazmiyorsa yazi bulunamamistir.
- `SBFLockScreenDateView bulunamadi`: saat/widget kismi baglanamamis.

## Fontlar
`layout/Library/Modern1218/Fonts/` icindeki SF Pro Rounded, New York, SF Compact ve SF Mono
dosyalari Apple'in fontlaridir (yalnizca rakam/harf araligina kucultuldu) ve kisisel kullanim icindir.
**Bu repoyu PRIVATE (ozel) tut ve .deb dosyasini baskalarina dagitma.**
