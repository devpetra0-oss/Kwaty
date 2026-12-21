import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/presentation/screens/verse_share/verse_cards.dart';

// The longest verse in the Bible (أستير ٨ : ٩, 447 chars).
const _longest =
    'فَدُعِيَ كُتَّابُ الْمَلِكِ فِي ذلِكَ الْوَقْتِ فِي الشَّهْرِ الثَّالِثِ، أَيْ شَهْرِ سِيوَانَ، فِي الثَّالِثِ وَالْعِشْرِينَ مِنْهُ، وَكُتِبَ حَسَبَ كُلِّ مَا أَمَرَ بِهِ مُرْدَخَايُ إِلَى الْيَهُودِ وَإِلَى الْمَرَازِبَةِ وَالْوُلاَةِ وَرُؤَسَاءِ الْبُلْدَانِ الَّتِي مِنَ الْهِنْدِ إِلَى كُوشَ، مِئَةٍ وَسَبْعٍ وَعِشْرِينَ كُورَةً، إِلَى كُلِّ كُورَةٍ بِكِتَابَتِهَا وَكُلِّ شَعْبٍ بِلِسَانِهِ، وَإِلَى الْيَهُودِ بِكِتَابَتِهِمْ وَلِسَانِهِمْ.';

Future<void> _loadFonts() async {
  const families = {
    'Almarai': ['Light', 'Regular', 'Bold', 'ExtraBold'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final w in e.value) {
      final bytes = File('assets/fonts/${e.key}-$w.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  for (final format in VerseCardFormat.values) {
    for (final theme in VerseCardTheme.values) {
      for (final (name, verse) in [
        ('short', 'يسوع بكى.'),
        ('longest', _longest),
      ]) {
        testWidgets('$name verse fits ${format.name}/${theme.name}', (t) async {
          final size = VerseCard.nativeSize(format);
          await t.pumpWidget(
            Directionality(
              textDirection: TextDirection.rtl,
              child: Center(
                child: SizedBox.fromSize(
                  size: size,
                  child: VerseCard(
                    theme: theme,
                    format: format,
                    verse: verse,
                    reference: 'أستير ٨ : ٩',
                    label: 'من الكتاب المقدس',
                    showLogo: false,
                    userName: 'مينا',
                  ),
                ),
              ),
            ),
          );
          expect(t.takeException(), isNull);
          expect(find.textContaining('من الكتاب المقدس'), findsOneWidget);
          expect(find.textContaining(verse.substring(0, 8)), findsOneWidget);
        });
      }
    }
  }
}
