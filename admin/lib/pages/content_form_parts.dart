import 'package:flutter/material.dart';

import '../core.dart';

/// Formdaki dil bölümü (Türkçe / İngilizce içerik) — görsel olarak ayrılmış, panel paletiyle uyumlu.
class LanguageSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  const LanguageSection({super.key, required this.title, this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(
          color: C.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.translate, size: 18, color: C.accent),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: C.text))),
          ]),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: const TextStyle(fontSize: 12.5, color: C.text2)),
          ],
          const SizedBox(height: 10),
          ...children,
        ]),
      );
}

/// Renkli bilgi/uyarı satırı.
class FormNotice extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;
  final String text;
  const FormNotice({super.key, required this.icon, required this.color, required this.background, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12, top: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: C.text))),
        ]),
      );
}

/// Türkçe değişip İngilizcesi değişmeyen alanlar için uyarı + açık onay kutusu.
class StaleTranslationNotice extends StatelessWidget {
  final List<String> fields;
  final bool confirmed;
  final String? error;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  const StaleTranslationNotice({
    super.key,
    required this.fields,
    required this.confirmed,
    required this.error,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Material(
        // ListTile dokunma efekti için kendi Material'ı (renkli kutu efekti gizlemesin).
        color: C.warningSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: error != null ? C.danger : C.warning),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.warning_amber_rounded, color: C.warning, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Türkçe içerik değişti ama İngilizce karşılığı değişmedi: ${fields.join(', ')}. '
                  'Eski İngilizce çeviri artık doğru olmayabilir.',
                  style: const TextStyle(color: C.text),
                ),
              ),
            ]),
            CheckboxListTile(
              key: const ValueKey('stale-confirm'),
              value: confirmed,
              onChanged: enabled ? (v) => onChanged(v ?? false) : null,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text('İngilizce karşılıklarını kontrol ettim; güncel.'),
              subtitle: error == null ? null : Text(error!, style: const TextStyle(color: C.danger)),
            ),
          ]),
        ),
      );
}

/// Listedeki "İngilizce eksik" rozeti.
class MissingEnglishBadge extends StatelessWidget {
  const MissingEnglishBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: C.warningSoft, borderRadius: BorderRadius.circular(999)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.translate, size: 14, color: C.warning),
          SizedBox(width: 4),
          Text('İngilizce eksik', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.text)),
        ]),
      );
}
