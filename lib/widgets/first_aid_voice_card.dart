// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../theme/radar_theme.dart';

/// 100% Çevrimdışı Türkçe Sesli İlk Yardım & Enkaz Hayatta Kalma Koçu (karanlıkta tek dokunuşla dinlenir).
class FirstAidVoiceCard extends StatelessWidget {
  final ValueChanged<String> onSpeak;
  final VoidCallback onStopSpeak;

  const FirstAidVoiceCard({
    super.key,
    required this.onSpeak,
    required this.onStopSpeak,
  });

  static const List<({String title, IconData icon, Color color, String speech})> _guides = [
    (
      title: 'Kanama Durdurma',
      icon: Icons.bloodtype_rounded,
      color: RadarColors.criticalRed,
      speech:
          'Kanama durdurma protokolü. Temiz bir bez veya giysi ile yaranın üzerine kesintisiz kuvvetli baskı uygulayın. '
          'Kan bezi aşarsa ilk bezi kaldırmayın, üzerine yeni bez koyup bastırmaya devam edin. '
          'Yaralı uzvu mümkünse kalp seviyesinden yukarı kaldırın. Hayati fışkıran uzuv kanamasında yaranın 5 santim yukarısına sıkı turnike bağlayın ve saati not edin.',
    ),
    (
      title: 'Enkazda Toz & Nefes',
      icon: Icons.air_rounded,
      color: RadarColors.infoCyan,
      speech:
          'Enkaz altında nefes ve enerji tasarrufu. Ağzınızı ve burnunuzu mutlaka bir bez, tişört veya maske ile kapatarak toz solumayı önleyin. '
          'Gereksiz yere bağırıp oksijen tüketmeyin; bunun yerine borulara, duvara veya sert yüzeye ritmik olarak üç kez vurun ve telefonun düdüğünü kullanın. '
          'Panik yapmadan burnunuzdan yavaş nefes alıp verin.',
    ),
    (
      title: 'Hipotermi & Soğuk',
      icon: Icons.ac_unit_rounded,
      color: RadarColors.warningAmber,
      speech:
          'Soğuk ve hipotermi koruması. Islak kıyafetleri mümkünse çıkarın, baş ve boyun bölgesini mutlaka kapatın. '
          'Beton zeminle doğrudan teması kesmek için altınıza karton, mont veya çanta koyun. '
          'Termal battaniye varsa parlak yüzeyi vücuda bakacak şekilde sarılın ve küçük hareketlerle kan dolaşımını koruyun.',
    ),
    (
      title: 'Kırık & Şok Pozisyonu',
      icon: Icons.personal_injury_rounded,
      color: RadarColors.liveGreen,
      speech:
          'Kırık ve şok ilk yardımı. Kırık şüphesi olan uzvu asla yerine oturtmaya çalışmayın; sert bir karton veya tahta ile bulunduğu pozisyonda sabitleyin. '
          'Yaralıda baş dönmesi, soğuk terleme ve solgunluk varsa sırt üstü yatırın, başını yana çevirin ve bacaklarını 30 santim yukarı kaldırın. '
          'Bilinci kapalıysa ağızdan su veya yiyecek vermeyin.',
    ),
    (
      title: 'Gaz & Elektrik Güvenliği',
      icon: Icons.electric_bolt_rounded,
      color: RadarColors.warningAmber,
      speech:
          'Sarsıntı sonrası bina güvenliği. Asla kibrit, çakmak yakmayın ve elektrik düğmelerine dokunmayın; sadece telefon feneri kullanın. '
          'Doğalgaz kokusu alırsanız ana vanayı kapatın, pencereleri açın ve binayı derhal terk edin. '
          'Asansör kullanmayın, merdiven korkuluklarından destek alarak açık toplanma alanına geçin.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: RadarColors.criticalRed.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.medical_services_rounded, color: RadarColors.criticalRed, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'İnternetsiz Sesli İlk Yardım & Hayatta Kalma Koçu',
                        style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Karanlıkta ekrana bakmadan tek dokunuşla Türkçe sesli dinleyin',
                        style: TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Sesi Durdur',
                  onPressed: onStopSpeak,
                  icon: const Icon(Icons.stop_circle_outlined, color: RadarColors.textSecondary, size: 21),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: _guides.map((g) {
                return ActionChip(
                  avatar: Icon(g.icon, size: 16, color: g.color),
                  label: Text(
                    g.title,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                  backgroundColor: RadarColors.surfaceElevated,
                  side: BorderSide(color: g.color.withValues(alpha: 0.55)),
                  onPressed: () => onSpeak(g.speech),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
