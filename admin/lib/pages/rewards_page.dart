import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../content_rules.dart';
import '../core.dart';
import '../responsive.dart';
import 'content_form_parts.dart';
import 'reward_form.dart';

/// Market ödülleri. İki dilli form: [RewardFormDialog] (İngilizce `name_en`/`description_en`).
/// Düzenleme transaction ile yapılır: yönetici stoku değiştirmediyse `stock` HİÇ yazılmaz (bu sırada
/// gerçekleşen talep düşüşleri korunur); değiştirdiyse ve stok bu arada değiştiyse kayıt durur
/// ([planRewardUpdate]). Talep/stok/XP iş mantığı (Cloud Functions) DEĞİŞMEDİ.
class RewardsPage extends StatelessWidget {
  const RewardsPage({super.key});

  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('rewards');

  Future<void> _edit(BuildContext context, DocumentSnapshot<Map<String, dynamic>> doc) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RewardFormDialog(
        initial: doc.data(),
        onSubmit: (draft, loadedStock) async {
          // Çakışma transaction'ın DÖNÜŞ değeriyle taşınır (handler içinden istisna fırlatmak platforma göre
          // sarmalanabilir); çakışmada hiçbir şey yazılmaz.
          final conflict = await FirebaseFirestore.instance.runTransaction<RewardStockConflict?>((tx) async {
            final snap = await tx.get(doc.reference);
            final current = snap.data()?['stock'];
            final currentStock = current is num ? current.toInt() : null;
            final plan = planRewardUpdate(form: draft, loadedStock: loadedStock, currentStock: currentStock);
            if (plan.conflict != null) return RewardStockConflict(plan.conflict!, currentStock);
            tx.update(doc.reference, {...plan.patch, 'updatedAt': FieldValue.serverTimestamp()});
            return null;
          });
          if (conflict != null) throw conflict;
        },
      ),
    );
    if (saved == true && context.mounted) snack(context, 'Ödül güncellendi');
  }

  Future<void> _create(BuildContext context, int nextOrder) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RewardFormDialog(
        onSubmit: (draft, _) => _col.add({
          ...rewardCreatePayload(draft, order: nextOrder),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }),
      ),
    );
    if (saved == true && context.mounted) snack(context, 'Ödül eklendi');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _col.snapshots(),
      builder: (context, s) {
        final docs = s.hasData
            ? ([...s.data!.docs]
              ..sort((a, b) => ((a.data()['order'] as num?) ?? 99).compareTo((b.data()['order'] as num?) ?? 99)))
            : const <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        final nextOrder = docs.fold<int>(0, (m, d) {
              final o = d.data()['order'];
              return o is num && o.toInt() > m ? o.toInt() : m;
            }) +
            1;
        final missingEn = docs.where((d) => !rewardHasEnglish(d.data())).length;
        return AdminPage(
          title: 'Market Ödülleri',
          floatingActionButton: s.hasData
              ? FloatingActionButton.extended(
                  key: const ValueKey('r-new'),
                  onPressed: () => _create(context, nextOrder),
                  icon: const Icon(Icons.add),
                  label: const Text('Yeni ödül'),
                )
              : null,
          body: () {
            if (s.hasError) return Center(child: Text('${s.error}'));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            if (docs.isEmpty) {
              return const Center(
                  child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Ödül yok. "Yeni ödül" ile ekleyin veya Ayarlar > "Varsayılan verileri oluştur" kullanın.',
                    textAlign: TextAlign.center),
              ));
            }
            return ListView(padding: EdgeInsets.all(pagePadding(context)), children: [
              if (missingEn > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('$missingEn ödülün İngilizce içeriği eksik (uygulamada Türkçe gösterilir).',
                      key: const ValueKey('r-missing-en-count'), style: const TextStyle(color: C.warning)),
                ),
              for (final d in docs)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.card_giftcard, color: d.data()['active'] == true ? C.accent : C.text2),
                    title: Text(d.data()['name'] ?? ''),
                    subtitle: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(
                        '${numFmt.format(d.data()['priceXp'] ?? 0)} XP · stok: ${d.data()['stock'] ?? 'sınırsız'} · '
                        '${d.data()['active'] == true ? 'aktif' : 'pasif'}',
                      ),
                      if (!rewardHasEnglish(d.data())) const MissingEnglishBadge(),
                    ]),
                    trailing: IconButton(
                        tooltip: 'Düzenle', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, d)),
                  ),
                ),
              const SizedBox(height: 80),
            ]);
          }(),
        );
      },
    );
  }
}
