import 'package:flutter/material.dart';

import '../content_rules.dart';
import '../core.dart';
import 'content_form_parts.dart';

/// İki dilli soru ekleme/düzenleme diyaloğu. Kaydetme diyalog içinde yapılır: başarısız olursa form
/// AÇIK kalır ve girilenler korunur; kayıt sürerken ikinci gönderim engellenir.
class QuestionFormDialog extends StatefulWidget {
  /// Düzenlenen belgenin verisi (yeni soruda null). İngilizcesi eksik eski belgeler de açılabilir.
  final Map<String, dynamic>? initial;
  final String defaultCategory;

  /// Firestore'a yazar; hata fırlatırsa diyalog açık kalır.
  final Future<void> Function(QuestionDraft draft) onSubmit;

  const QuestionFormDialog({super.key, this.initial, this.defaultCategory = 'environment', required this.onSubmit});

  @override
  State<QuestionFormDialog> createState() => _QuestionFormDialogState();
}

class _QuestionFormDialogState extends State<QuestionFormDialog> {
  late final QuestionDraft? _original =
      widget.initial == null ? null : QuestionDraft.fromDoc(widget.initial!, fallbackCategory: widget.defaultCategory);
  late final QuestionDraft _start = _original?.copy() ?? QuestionDraft.empty(category: widget.defaultCategory);
  late final _text = TextEditingController(text: _start.text);
  late final _opts = [for (final o in _start.options) TextEditingController(text: o)];
  late final _textEn = TextEditingController(text: _start.textEn);
  late final _optsEn = [for (final o in _start.optionsEn) TextEditingController(text: o)];
  late final _expl = TextEditingController(text: _start.explanation);
  late String _category = _start.category;
  late int _correct = _start.correctIndex;
  late bool _published = _start.published;
  bool _staleConfirmed = false;
  bool _busy = false;
  String? _saveError;
  FieldErrors _errors = const {};

  bool get _isNew => widget.initial == null;
  bool get _legacyWithoutEnglish => !_isNew && !questionHasEnglish(widget.initial!);

  QuestionDraft get _draft => QuestionDraft(
        category: _category,
        text: _text.text,
        options: [for (final c in _opts) c.text],
        textEn: _textEn.text,
        optionsEn: [for (final c in _optsEn) c.text],
        correctIndex: _correct,
        explanation: _expl.text,
        published: _published,
      );

  List<String> get _stale => _original == null ? const [] : staleQuestionFields(_original, _draft);

  @override
  void dispose() {
    for (final c in [_text, _textEn, _expl, ..._opts, ..._optsEn]) {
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
    if (_busy) return; // çift gönderim
    final errors = validateQuestion(_draft, original: _original, staleConfirmed: _staleConfirmed);
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _saveError = null;
    });
    try {
      await widget.onSubmit(_draft);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _saveError = adminSaveErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _optionField(TextEditingController c, String key, int i, String lang) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: ValueKey('q-$key'),
          controller: c,
          enabled: !_busy,
          onChanged: (_) => _changed(),
          decoration: InputDecoration(
            labelText: '$lang ${optionLetter(i)} seçeneği${_correct == i ? ' (doğru cevap)' : ''}',
            errorText: _errors[key],
            prefixIcon: Icon(_correct == i ? Icons.check_circle : Icons.circle_outlined,
                size: 18, color: _correct == i ? C.primary : C.muted),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final stale = _stale;
    return AlertDialog(
      title: Text(_isNew ? 'Yeni soru' : 'Soruyu düzenle'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_legacyWithoutEnglish)
              const FormNotice(
                key: ValueKey('q-legacy-notice'),
                icon: Icons.translate,
                color: C.warning,
                background: C.warningSoft,
                text: 'Bu sorunun İngilizce içeriği eksik. Kaydetmek için İngilizce soru metnini ve dört '
                    'İngilizce seçeneği doldurun.',
              ),
            DropdownButtonFormField<String>(
              key: const ValueKey('q-category'),
              isExpanded: true, // dar pencerede uzun kategori adı taşmaz (kısaltılır)
              initialValue: _category,
              decoration: InputDecoration(labelText: 'Kategori', errorText: _errors['category']),
              items: [for (final e in quizCategories.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: _busy ? null : (v) => setState(() => _category = v!),
            ),
            const SizedBox(height: 12),
            Text('Doğru cevap (iki dil için ortak)', style: TextStyle(color: C.text2, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            SegmentedButton<int>(
              key: const ValueKey('q-correct'),
              // Çok dar pencerede (telefon) seçili işareti gizlenir; harfler sığar. Genişte önceki görünüm.
              showSelectedIcon: MediaQuery.sizeOf(context).width >= 360,
              segments: [for (var i = 0; i < 4; i++) ButtonSegment(value: i, label: Text(optionLetter(i)))],
              selected: {_correct},
              onSelectionChanged: _busy ? null : (v) => setState(() => _correct = v.first),
            ),
            const SizedBox(height: 12),
            LanguageSection(
              key: const ValueKey('q-section-tr'),
              title: 'Türkçe içerik',
              children: [
                TextField(
                  key: const ValueKey('q-text'),
                  controller: _text,
                  enabled: !_busy,
                  maxLines: 3,
                  minLines: 1,
                  onChanged: (_) => _changed(),
                  decoration: InputDecoration(labelText: 'Türkçe soru metni', errorText: _errors['text']),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < 4; i++) _optionField(_opts[i], 'option$i', i, 'Türkçe'),
              ],
            ),
            const SizedBox(height: 12),
            LanguageSection(
              key: const ValueKey('q-section-en'),
              title: 'İngilizce içerik',
              subtitle: 'Seçenekler Türkçe ile AYNI sırada girilmelidir (A↔A, B↔B …).',
              children: [
                TextField(
                  key: const ValueKey('q-textEn'),
                  controller: _textEn,
                  enabled: !_busy,
                  maxLines: 3,
                  minLines: 1,
                  onChanged: (_) => _changed(),
                  decoration: InputDecoration(labelText: 'İngilizce soru metni', errorText: _errors['textEn']),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < 4; i++) _optionField(_optsEn[i], 'optionEn$i', i, 'İngilizce'),
              ],
            ),
            if (stale.isNotEmpty) ...[
              const SizedBox(height: 12),
              StaleTranslationNotice(
                key: const ValueKey('q-stale'),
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
            TextField(
              key: const ValueKey('q-explanation'),
              controller: _expl,
              enabled: !_busy,
              onChanged: (_) => _changed(),
              decoration: InputDecoration(labelText: 'Açıklama (isteğe bağlı)', errorText: _errors['explanation']),
            ),
            SwitchListTile(
              key: const ValueKey('q-published'),
              value: _published,
              onChanged: _busy ? null : (v) => setState(() => _published = v),
              title: const Text('Yayında'),
            ),
            if (_errors.isNotEmpty)
              const FormNotice(
                key: ValueKey('q-invalid'),
                icon: Icons.error_outline,
                color: C.danger,
                background: C.dangerSoft,
                text: 'Eksik veya geçersiz alanlar var. Lütfen işaretli alanları düzeltin.',
              ),
            if (_saveError != null)
              FormNotice(
                key: const ValueKey('q-save-error'),
                icon: Icons.cloud_off,
                color: C.danger,
                background: C.dangerSoft,
                text: _saveError!,
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          key: const ValueKey('q-save'),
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
