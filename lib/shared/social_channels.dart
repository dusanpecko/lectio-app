import 'package:flutter/material.dart';

/// Sociálne siete lectio.one. Každá je v inom jazyku (Dušan 19. 12. 2026,
/// rovnako ako web `backend/src/lib/contact.ts` a automatické príspevky):
/// Facebook po slovensky, Instagram po anglicky, kanál na WhatsAppe po
/// španielsky. Francúzsku sieť nemáme.
class SocialChannel {
  /// facebook | instagram | whatsapp — aj kľúč prekladov a udalostí v Umami.
  final String key;
  final String url;

  /// Jazyk príspevkov v sieti.
  final String lang;

  /// Značka siete (Simple Icons, CC0) v assets/images.
  final String asset;
  final Color color;

  /// Pozadie karty na úvode (vľavo hore → vpravo dole). Tmavšie odtiene
  /// značky, aby biely text bol čitateľný; svetlá farba značky ostáva v logu.
  final List<Color> cardGradient;

  const SocialChannel({
    required this.key,
    required this.url,
    required this.lang,
    required this.asset,
    required this.color,
    required this.cardGradient,
  });
}

const List<SocialChannel> kSocialChannels = [
  SocialChannel(
    key: 'facebook',
    url: 'https://www.facebook.com/lectio.one',
    lang: 'sk',
    asset: 'assets/images/social_facebook.svg',
    color: Color(0xFF0866FF),
    cardGradient: [Color(0xFF0866FF), Color(0xFF0447B5)],
  ),
  SocialChannel(
    key: 'instagram',
    url: 'https://www.instagram.com/lectio.one',
    lang: 'en',
    asset: 'assets/images/social_instagram.svg',
    color: Color(0xFFE4405F),
    cardGradient: [Color(0xFF833AB4), Color(0xFFC13584), Color(0xFFE1306C)],
  ),
  SocialChannel(
    key: 'whatsapp',
    url: 'https://whatsapp.com/channel/0029Vb8bG80ATRSk0VvDRf2J',
    lang: 'es',
    asset: 'assets/images/social_whatsapp.svg',
    color: Color(0xFF25D366),
    cardGradient: [Color(0xFF128C7E), Color(0xFF075E54)],
  ),
];

/// Sieť v jazyku appky (SK → Facebook, EN → Instagram, ES → WhatsApp),
/// pre FR `null`.
SocialChannel? socialChannelForLang(String lang) {
  for (final c in kSocialChannels) {
    if (c.lang == lang) return c;
  }
  return null;
}

/// Všetky siete, sieť v jazyku appky ako prvá (ako pätka webu).
List<SocialChannel> socialChannelsFor(String lang) {
  final own = socialChannelForLang(lang);
  if (own == null) return kSocialChannels;
  return [own, ...kSocialChannels.where((c) => c != own)];
}
