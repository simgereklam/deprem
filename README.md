# Anadolu Deprem Radarı (`deprem_uyari_sistemi`)

Türkiye için Kandilli Rasathanesi ve AFAD canlı verilerini kullanan anlık deprem takip, vektörel sismik radar ve erken uyarı Flutter uygulaması.

## Özellikler
- **Etkileşimli Türkiye Sismik Radarı:** Vektörel Türkiye haritası, açılıp kapatılabilen aktif fay hatları (KAF, DAF, BAF), yakınlaştırma/kaydırma ve dokunarak deprem detayı görüntüleme.
- **Çift Veri Kaynağı ve Otomatik Yedekleme:** Kandilli ve AFAD canlı akışları arasında seçim; birincil kaynak yanıt vermezse otomatik diğer kaynağa geçiş.
- **Akıllı Erken Uyarı Motoru:** İlk açılışta eski depremler için yanlış alarm çalmaz; yalnızca yeni ve son 15 dakika içinde gerçekleşmiş eşik üstü depremlerde tam ekran uyarı, döngülü siren ve titreşim başlatır.
- **81 İl Mesafe ve Dalga Hesabı:** Seçili şehre kuş uçuşu mesafe (km) ile tahmini P ve S dalgası varış süreleri.
- **Acil Durum Araçları:** 3150 Hz kurtarma deprem düdüğü, alarm testi, acil çağrı numaraları (112, 122, 168) ve Çök–Kapan–Tutun rehberi.

## Derleme ve Test
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
