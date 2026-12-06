# SpotlightBounce

iOS 12 jailbreak tweak: Spotlight acilirken (ana ekranda asagi cekince) bounce / yaylanma efekti ekler.
Ayarlar -> SpotlightBounce'tan acma/kapama, damping, baslangic boyutu ve sure ayarlanabilir (respring gerekmez).

## Derleme (GitHub Actions)
1. Repoya push et (`.github` klasoru dahil).
2. **Actions** -> son "Build tweak" calismasi -> **Artifacts** -> `SpotlightBounce-deb`.
3. `.deb` dosyasini kur, respring at.

## Sorun giderme
Cihazda Console / `idevicesyslog` ile `SpotlightBounce` kelimesini filtrele.
Spotlight acilinca `[SpotlightBounce] ...` satiri gorunuyorsa hook calisiyordur.
