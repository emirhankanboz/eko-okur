/// Paylaşım kartı işlemlerinde kullanıcıya AYNEN gösterilebilecek, seçili dilde hata mesajı (2026-11-28).
///
/// Teknik ayrıntı (eklenti/platform hata türü, kodu, yığın izi) bu sınıfa KONMAZ; o bilgi yalnızca debug derlemesinde,
/// maskelenerek loglanır. [SharePreviewSheet] bu tür dışındaki her hatayı işlemin genel, yerelleştirilmiş mesajına çevirir.
class ShareFailure implements Exception {
  final String message;
  const ShareFailure(this.message);

  @override
  String toString() => message;
}
