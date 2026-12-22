// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../theme/radar_theme.dart';

/// "Ben de Hissettim" kişisel çevrimdışı deprem günlüğü arşivi kartı.
class FeltJournalCard extends StatelessWidget {
  final List<FeltQuakeEntry> entries;
  final ValueChanged<int> onDeleteAt;

  const FeltJournalCard({
    super.key,
    required this.entries,
    required this.onDeleteAt,
  });

  Color _levelColor(String level) {
    if (level == 'Şiddetli') return RadarColors.criticalRed;
    if (level == 'Orta') return RadarColors.warningAmber;
    return RadarColors.liveGreen;
  }

  String _formatDate(DateTime utc) {
    final tr = utc.add(const Duration(hours: 3));
    return '${tr.day.toString().padLeft(2, '0')}.${tr.month.toString().padLeft(2, '0')} '
        '${tr.hour.toString().padLeft(2, '0')}:${tr.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RadarColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: RadarColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        leading: const Icon(Icons.menu_book_rounded, color: RadarColors.infoCyan),
        title: const Text(
          'Ben de Hissettim (Kişisel Deprem Günlüğü)',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          entries.isEmpty
              ? 'Deprem detay kartından tek dokunuşla hissettiğiniz sarsıntıları kaydedin'
              : '${entries.length} kayıt cihazınızda çevrimdışı saklanıyor',
          style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
        ),
        children: entries.isEmpty
            ? [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'Henüz kayıt yok. Harita sekmesinde herhangi bir depreme dokunup "Ben de Hissettim" butonunu kullanabilirsiniz.',
                    style: TextStyle(fontSize: 12, color: RadarColors.textSecondary),
                  ),
                ),
              ]
            : entries.asMap().entries.map((item) {
                final idx = item.key;
                final e = item.value;
                final c = _levelColor(e.feltLevel);
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                      color: c.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: c.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      e.feltLevel,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: c),
                    ),
                  ),
                  title: Text(
                    'M ${e.magnitude.toStringAsFixed(1)} • ${e.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    e.note.isNotEmpty
                        ? '${_formatDate(e.savedAtUtc)} • ${e.note}'
                        : _formatDate(e.savedAtUtc),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: RadarColors.textSecondary),
                  ),
                  trailing: IconButton(
                    tooltip: 'Kaydı Sil',
                    icon: const Icon(
                      Icons.delete_outline,
                      color: RadarColors.criticalRed,
                      size: 18,
                    ),
                    onPressed: () => onDeleteAt(idx),
                  ),
                );
              }).toList(),
      ),
    );
  }
}
