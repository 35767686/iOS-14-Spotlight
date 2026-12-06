# SpotlightBounce

iOS 12 jailbreak tweak: Spotlight acilirken (ana ekranda asagi cekince) bounce / yaylanma efekti ekler.

## Derleme (GitHub Actions)
1. Repoya push et.
2. **Actions** sekmesi -> son "Build tweak" calismasi -> **Artifacts** -> `SpotlightBounce-deb`.
3. Zip'ten cikan `.deb` dosyasini Filza / Sileo / Zebra ile kur, sonra respring at.

## Ayar
`Tweak.xm` icindeki `SBBounceView` fonksiyonu:
- `usingSpringWithDamping` (dusuk = daha cok ziplar)
- `CGAffineTransformMakeScale` (baslangic boyutu)
- sure (`0.75`)
