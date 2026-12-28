/// Aramada Türkçe harfleri ve büyük/küçük farkını yok sayar.
String sade(String s) => s
    .replaceAll('İ', 'i')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ç', 'c')
    .replaceAll('ğ', 'g')
    .replaceAll('ö', 'o')
    .replaceAll('ş', 's')
    .replaceAll('ü', 'u')
    .replaceAll('â', 'a')
    .replaceAll('î', 'i')
    .replaceAll('û', 'u');

/// Sorgudaki her kelime metinde geçiyor mu?
bool eslesir(String metin, String sorgu) {
  final m = sade(metin);
  final kelimeler =
      sade(sorgu).split(RegExp(r'\s+')).where((k) => k.isNotEmpty);
  return kelimeler.isNotEmpty && kelimeler.every(m.contains);
}
