import 'package:flutter/material.dart';

import '../content_rules.dart';
import '../core.dart';
import 'content_form_parts.dart';

/// Kayıt sırasında stok, form açıldıktan sonra başka bir işlemle (ör. kullanıcı talebi) değiştiyse
/// fırlatılır. Diyalog açık kalır; [currentStock] yeni karşılaştırma tabanı olur.
class RewardStockConflict implements Exception {
  final String message;
  final int? currentStock;
  RewardStockConflict(this.message, this.currentStock);
  @override
  String toString() => message;
}

/// İki dilli ödül ekleme/düzenleme diyaloğu. Kaydetme diyalog içinde yapılır: başarısız olursa form
/// açık kalır; kayıt sürerken ikinci gönderim engellenir.
class RewardFormDialog extends StatefulWidget {
  final Map<String, dynamic>? initial;

  /// [loadedStock]: formun karşılaştırma tabanı (açılıştaki stok; çakışmadan sonra güncel stok).
  final Future<void> Function(RewardDraft draft, int? loadedStock) onSubmit;

  const RewardFormDialog({super.key, this.initial, required this.onSubmit});

  @override
  State<RewardFormDialog> createState() => _RewardFormDialogState();
}

class _RewardFormDialogState extends State<RewardFormDialog> {
  late final RewardDraft? _original = widget.initial == null ? null : RewardDraft.fromDoc(widget.initial!);
  late final RewardDraft _start = _original?.copy() ?? RewardDraft.empty();
  late final _name = TextEditingController(text: _start.name);
  late final _desc = TextEditingController(text: _start.description);
  late final _nameEn = TextEditingController(text: _start.nameEn);
  late final _descEn = TextEditingController(text: _start.descriptionEn);
  late final _price = TextEditingController(text: _start.priceXp);
  late final _stock = TextEditingController(text: _start.stock);
  late String _icon = _start.icon;
  late bool _active = _start.active;
  late int? _loadedStock = _original?.stockValue;
  bool _staleConfirmed = false;
  bool _busy = false;
  String? _saveError;
  FieldErrors _errors = const {};

  bool get _isNew => widget.initial == null;
  bool get _legacyWithoutEnglish => !_isNew && !rewardHasEnglish(widget.initial!);

  RewardDraft get _draft => RewardDraft(
        name: _name.text,
        description: _desc.text,
        nameEn: _nameEn.text,
        descriptionEn: _descEn.text,
        priceXp: _price.text,
        stock: _stock.text,
        icon: _icon,
        active: _active,
      );

  List<String> get _stale => _original == null ? const [] : staleRewardFields(_original, _draft);

  @override
  void dispose() {
    for (final c in [_name, _desc, _nameEn, _descEn, _price, _stock]) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() {
        _errors = const {};
        _saveError = null;
        if (_stale.isEmpty) _staleConfirmed = false;
      });

  Future<void> _save() async {
    if (_busy) return;
    final errors = validateReward(_draft, original: _original, staleConfirmed: _staleConfirmed);
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _saveError = null;
    });
    try {
      await widget.onSubmit(_draft, _loadedStock);
      if (mounted) Navigator.of(context).pop(true);
    } on RewardStockConflict catch (e) {
      if (mounted) {
        setState(() {
          _saveError = e.message;
          _loadedStock = e.currentStock; // yönetici yeni değeri görüp bilinçli olarak tekrar kaydedebilir
        });
      }
    } catch (e) {
      if (mounted) setState(() => _saveError = adminSaveErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(TextEditingController c, String key, String label, {int maxLines = 1, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: ValueKey('r-$key'),
          controller: c,
          enabled: !_busy,
          maxLines: maxLines,
          minLines: 1,
          keyboardType: type,
          onChanged: (_) => _changed(),
          decoration: InputDecoration(labelText: label, errorText: _errors[key]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final stale = _stale;
    return AlertDialog(
      title: Text(_isNew ? 'Yeni ödül' : 'Ödülü düzenle: ${widget.initial!['name'] ?? ''}'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_legacyWithoutEnglish)
              const FormNotice(
                key: ValueKey('r-legacy-notice'),
                icon: Icons.translate,
                color: C.warning,
                background: C.warningSoft,
                text: 'Bu ödülün İngilizce içeriği eksik. Kaydetmek için İngilizce adı ve açıklamayı doldurun.',
              ),
            LanguageSection(
              key: const ValueKey('r-section-tr'),
              title: 'Türkçe içerik',
              children: [
                _field(_name, 'name', 'Türkçe ödül adı'),
                _field(_desc, 'description', 'Türkçe açıklama', maxLines: 3),
              ],
            ),
            const SizedBox(height: 12),
            LanguageSection(
              key: const ValueKey('r-section-en'),
              title: 'İngilizce içerik',
              children: [
                _field(_nameEn, 'nameEn', 'İngilizce ödül adı'),
                _field(_descEn, 'descriptionEn', 'İngilizce açıklama', maxLines: 3),
              ],
            ),
            if (stale.isNotEmpty) ...[
              const SizedBox(height: 12),
              StaleTranslationNotice(
                key: const ValueKey('r-stale'),
                fields: stale,
                confirmed: _staleConfirmed,
                error: _errors['staleConfirm'],
                enabled: !_busy,
                onChanged: (v) => setState(() {
                  _staleConfirmed = v;
                  _errors = const {};
                }),
              ),
            ],
            const SizedBox(height: 12),
            _field(_price, 'priceXp', 'XP maliyeti', type: TextInputType.number),
            _field(_stock, 'stock', 'Stok / talep kapasitesi (boş = sınırsız)', type: TextInputType.number),
            DropdownButtonFormField<String>(
              key: const ValueKey('r-icon'),
              isExpanded: true,
              initialValue: _icon,
              decoration: const InputDecoration(labelText: 'Görsel (simge)'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Varsayılan (hediye)')),
                for (final e in rewardIconOptions.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: _busy ? null : (v) => setState(() => _icon = v ?? ''),
            ),
            SwitchListTile(
              key: const ValueKey('r-active'),
              value: _active,
              onChanged: _busy ? null : (v) => setState(() => _active = v),
              title: const Text('Aktif (markette görünür)'),
            ),
            if (_errors.isNotEmpty)
              const FormNotice(
                key: ValueKey('r-invalid'),
                icon: Icons.error_outline,
                color: C.danger,
                background: C.dangerSoft,
                text: 'Eksik veya geçersiz alanlar var. Lütfen işaretli alanları düzeltin.',
              ),
            if (_saveError != null)
              FormNotice(
                key: const ValueKey('r-save-error'),
                icon: Icons.cloud_off,
                color: C.danger,
                background: C.dangerSoft,
                text: _saveError!,
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
        FilledButton(
          key: const ValueKey('r-save'),
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}
