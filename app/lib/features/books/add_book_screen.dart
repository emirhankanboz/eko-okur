import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/l10n.dart';

/// Kitap adı / yazar adı yalnızca boşluk, noktalama veya sembolden oluşamaz (sunucudaki `compactText` denetimiyle aynı
/// amaç: en az bir harf veya rakam). Geçerliyse null.
String? bookTextError(String? v, String label, AppLocalizations l10n) =>
    RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(v ?? '') ? null : l10n.bookTextInvalid(label);

/// Kitap ekleme ve düzenleme formu. Yeni kitap yönetici ONAYINA gönderilir (2026-11-28); [initial] verilip [bookId]
/// verilmezse (reddedilen/iptal edilen talebi düzeltip yeniden gönderme) form dolu açılır ve YENİ talep oluşturur.
/// [bookId] ve [initial] verilirse düzenleme modunda açılır (XP kazandırmaz).
class AddBookScreen extends StatefulWidget {
  final String? bookId;
  final Map<String, dynamic>? initial;
  const AddBookScreen({super.key, this.bookId, this.initial});

  bool get isEdit => bookId != null;
  @override
  State<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends State<AddBookScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _author = TextEditingController();
  final _pages = TextEditingController();
  final _review = TextEditingController();
  // Aynı form tekrar gönderilirse (ör. ağ hatası sonrası) çift XP oluşmaz.
  final String _requestId = Api.newRequestId();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i != null) {
      _title.text = (i['title'] ?? '').toString();
      _author.text = (i['author'] ?? '').toString();
      _pages.text = (i['pages'] ?? '').toString();
      _review.text = (i['review'] ?? '').toString();
    }
    _pages.addListener(() => setState(() {}));
    _review.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_title, _author, _pages, _review]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      if (widget.isEdit) {
        await Api.call('updateBook', {
          'bookId': widget.bookId,
          'title': _title.text.trim(),
          'author': _author.text.trim(),
          'pages': int.parse(_pages.text.trim()),
          'review': _review.text.trim(),
        });
        if (!mounted) return;
        showSnack(context, context.l10n.bookUpdated);
        Navigator.pop(context);
        return;
      }
      final r = await Api.call('addBook', {
        'requestId': _requestId,
        'title': _title.text.trim(),
        'author': _author.text.trim(),
        'pages': int.parse(_pages.text.trim()),
        'review': _review.text.trim(),
      });
      if (!mounted) return;
      // Kitap onay sistemi (2026-11-28): kitap yönetici onayına gider; XP onaydan sonra kazanılır.
      final l10n = context.l10n;
      showSnack(context, r['duplicate'] == true ? l10n.bookSubmittedDuplicate : l10n.bookSubmitted);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final pages = int.tryParse(_pages.text.trim()) ?? 0;
    final reviewLen = _review.text.trim().length;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(widget.isEdit ? l10n.bookEditTitle : l10n.booksFinishedBook)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Text(
              widget.isEdit ? l10n.bookEditNote : l10n.bookAddNote,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l10n.bookTitleLabel),
              validator: (v) =>
                  Validators.required(v, l10n.bookTitleLabel, max: 150, l10n: l10n) ?? bookTextError(v, l10n.bookTitleLabel, l10n),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _author,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: l10n.bookAuthorLabel),
              validator: (v) =>
                  Validators.required(v, l10n.bookAuthorLabel, max: 100, l10n: l10n) ?? bookTextError(v, l10n.bookAuthorLabel, l10n),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pages,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.bookPagesLabel,
                helperText: widget.isEdit
                    ? l10n.bookPagesEditHelper
                    : (pages > 0 ? l10n.bookPagesXpHelper(XpRules.bookXp(pages)) : null),
              ),
              validator: (v) => Validators.intRange(v, l10n.bookPagesValidationLabel, 1, 5000, l10n: l10n),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _review,
              minLines: 4,
              maxLines: 8,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.bookReviewLabel,
                alignLabelWithHint: true,
                helperText: reviewLen < XpRules.minReviewLength
                    ? l10n.bookReviewMinHelper(XpRules.minReviewLength, XpRules.minReviewLength - reviewLen)
                    : l10n.bookReviewGreat,
              ),
              validator: (v) =>
                  Validators.required(v, l10n.bookReviewValidationLabel, min: XpRules.minReviewLength, max: 2000, l10n: l10n),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(widget.isEdit ? l10n.bookSaveChanges : l10n.bookAddButton),
            ),
          ]),
        ),
      ),
    );
  }
}
