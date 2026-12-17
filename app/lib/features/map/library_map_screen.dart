import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/l10n.dart';

/// Google Maps'in resmî "search" bağlantı eylemini kullanır (bkz.
/// https://developers.google.com/maps/documentation/urls/get-started#search-action):
/// `query` parametresi belgelenen tek arama girdisidir. Koordinatları bu bağlantıya
/// güvenilir biçimde aktarıp sonuçların kesin olarak o noktaya göre sıralanacağını garanti
/// edecek resmî bir parametre YOKTUR; bu yüzden böyle bir vaatte bulunmuyoruz. Bunun yerine
/// "yakınımda" ifadesi, Google Maps'in KENDİ konum farkındalığını (uygulama zaten açıkken
/// sahip olduğu izni) kullanarak sonuçları kullanıcının bulunduğu bölgeye göre getirir — Eko
/// Okur bu arama için hiçbir konum izni istemez veya konum verisi göndermez/saklamaz.
/// Arama sorgusu seçili dildedir ("kütüphaneler yakınımda" / "libraries near me"); dil
/// verilmezse şablon dil (Türkçe) kullanılır.
Uri nearbyLibrariesMapsUri([AppLocalizations? l10n]) => Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent((l10n ?? templateL10n).libraryMapsQuery)}',
    );

/// "Kütüphaneler": tek bir butonla Google Maps'te yakındaki kütüphaneleri arar.
/// Google Maps uygulaması yüklüyse mümkün olduğunca onda, değilse tarayıcıda açılır
/// (`LaunchMode.externalApplication`). Adres, açık/kapalı bilgisi ve yol tarifi tamamen
/// Google Maps üzerinden incelenir — Eko Okur hiçbir kütüphane verisi veya konum tutmaz.
class LibraryMapScreen extends StatelessWidget {
  const LibraryMapScreen({super.key});

  Future<void> _open(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await launchUrl(nearbyLibrariesMapsUri(l10n), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showSnack(context, l10n.libraryMapsOpenError, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.librariesTitle)),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          EkoCard(
            elevated: true,
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconBadge(icon: Icons.local_library_rounded, color: AppColors.info, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l10n.libraryNearbyTitle, style: Theme.of(context).textTheme.titleMedium),
                    Text(l10n.libraryNearbySubtitle,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _open(context),
                icon: const Icon(Icons.map_rounded, size: 20),
                label: Text(l10n.libraryFindButton),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          EkoCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, color: AppColors.textSecondary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.libraryInfo,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
