import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../content_rules.dart';
import '../core.dart';
import '../responsive.dart';
import 'content_form_parts.dart';
import 'question_form.dart';

const _cats = quizCategories;

/// Yarışma soruları doğrudan Firestore'a yazılır; kurallar yalnızca yöneticiye izin verir
/// ve soru yapısını (4 seçenek, geçerli doğru cevap indeksi) doğrular. İki dilli form:
/// [QuestionFormDialog] (İngilizce `text_en`/`options_en`; doğrulama `content_rules.dart`).
class QuestionsPage extends StatefulWidget {
  const QuestionsPage({super.key});
  @override
  State<QuestionsPage> createState() => _QuestionsPageState();
}

class _QuestionsPageState extends State<QuestionsPage> {
  String _cat = 'environment';
  final _col = FirebaseFirestore.instance.collection('quizQuestions');

  Future<void> _edit([DocumentSnapshot<Map<String, dynamic>>? doc]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => QuestionFormDialog(
        initial: doc?.data(),
        defaultCategory: _cat,
        onSubmit: (draft) async {
          // Türkçe yapı aynen; İngilizce text_en/options_en; doğru cevap indeksi iki dil için ortak.
          final data = {...questionPayload(draft), 'updatedAt': FieldValue.serverTimestamp()};
          if (doc == null) {
            await _col.add({...data, 'createdAt': FieldValue.serverTimestamp()});
          } else {
            await doc.reference.update(data);
          }
        },
      ),
    );
    if (saved == true && mounted) snack(context, 'Soru kaydedildi');
  }

  @override
  Widget build(BuildContext context) {
    final pad = pagePadding(context);
    return AdminPage(
      title: 'Yarışma Soruları',
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('q-new'),
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Yeni soru'),
      ),
      body: Column(children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: AdaptiveChoiceBar<String>(
            keyPrefix: 'q-cat',
            segmentedMinWidth: 600,
            options: [for (final e in _cats.entries) (e.key, e.value)],
            selected: _cat,
            onSelected: (v) => setState(() => _cat = v),
          ),
        ),
        Expanded(
          child: StreamBuilder(
            stream: _col.where('category', isEqualTo: _cat).orderBy('createdAt', descending: true).snapshots(),
            builder: (context, s) {
              if (s.hasError) return Center(child: Text('${s.error}'));
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final docs = s.data!.docs;
              final pub = docs.where((d) => d.data()['published'] == true).length;
              final missingEn = docs.where((d) => !questionHasEnglish(d.data())).length;
              return ListView(padding: EdgeInsets.symmetric(horizontal: pad), children: [
                Text('${docs.length} soru · $pub yayında (yarışma için en az 10 yayında soru gerekir)',
                    style: TextStyle(color: pub < 10 ? C.warning : C.text2)),
                if (missingEn > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('$missingEn sorunun İngilizce içeriği eksik (uygulamada Türkçe gösterilir).',
                        key: const ValueKey('q-missing-en-count'), style: const TextStyle(color: C.warning)),
                  ),
                const SizedBox(height: 8),
                for (final d in docs)
                  QuestionTile(
                    key: ValueKey('q-tile-${d.id}'),
                    data: d.data(),
                    onPublished: (v) => d.reference.update({'published': v}).catchError((Object e) {
                      if (context.mounted) snack(context, '$e', error: true);
                    }),
                    onEdit: () => _edit(d),
                    onDelete: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Soruyu sil?'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
                          ],
                        ),
                      );
                      if (ok == true) await d.reference.delete();
                    },
                  ),
                const SizedBox(height: 80),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

/// Soru listesi satırı. Genişte önceki `ListTile` (yayın anahtarı solda, düzenle/sil sağda); dar alanda (telefon)
/// soru metni tam genişlikte, anahtar ve düğmeler alt satırda (48 px dokunma hedefleri).
class QuestionTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final ValueChanged<bool> onPublished;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const QuestionTile({super.key, required this.data, required this.onPublished, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final d = data;
    final subtitle = Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(
        'Doğru: ${(d['options'] as List?)?[(d['correctIndex'] as num?)?.toInt() ?? 0] ?? '-'}',
        style: const TextStyle(color: C.accent),
      ),
      if (!questionHasEnglish(d)) const MissingEnglishBadge(),
    ]);
    final published = Switch(value: d['published'] == true, onChanged: onPublished);
    final edit = IconButton(tooltip: 'Düzenle', icon: const Icon(Icons.edit_outlined), onPressed: onEdit);
    final delete = IconButton(tooltip: 'Sil', icon: const Icon(Icons.delete_outline, color: C.danger), onPressed: onDelete);
    return Card(
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 480) {
          return ListTile(
            title: Text(d['text'] ?? ''),
            subtitle: subtitle,
            leading: published,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [edit, delete]),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d['text'] ?? '', style: const TextStyle(fontSize: 15, color: C.text)),
            const SizedBox(height: 4),
            subtitle,
            Row(children: [
              published,
              const SizedBox(width: 6),
              Text(d['published'] == true ? 'Yayında' : 'Yayında değil', style: const TextStyle(color: C.text2)),
              const Spacer(),
              edit,
              delete,
            ]),
          ]),
        );
      }),
    );
  }
}
