import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/presentation/design/q_kit.dart';

void main() {
  tearDown(() => QC.dark = false);

  test('light mode: the design colors as they are', () {
    QC.dark = false;
    expect(QC.bg, const Color(0xFFFAF5EC));
    expect(QC.surface, const Color(0xFFFFFFFF));
    expect(QC.text, const Color(0xFF2B1712));
    const cream = Color(0xFFEFE5D6);
    expect(QC.adapt(cream), cream);
  });

  test('dark mode: dark page and cards, light text, white stays white', () {
    QC.dark = true;
    expect(QC.bg.computeLuminance(), lessThan(0.05));
    expect(QC.surface.computeLuminance(), lessThan(0.05));
    expect(QC.text.computeLuminance(), greaterThan(0.7));
    expect(QC.white, const Color(0xFFFFFFFF)); // text on brown buttons
  });

  test('dark mode: a hard-coded cream tile turns dark, brown text light', () {
    QC.dark = true;
    expect(
      QC.adapt(const Color(0xFFEFE5D6)).computeLuminance(),
      lessThan(0.05),
    );
    expect(
      QC.adapt(const Color(0xFF2B1712)).computeLuminance(),
      greaterThan(0.5),
    );
  });

  testWidgets('switching mode rebuilds widgets with the new colors', (t) async {
    final brightness = ValueNotifier(Brightness.light);
    await t.pumpWidget(
      ValueListenableBuilder<Brightness>(
        valueListenable: brightness,
        builder: (context, b, _) {
          QC.dark = b == Brightness.dark;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: ColoredBox(color: QC.bg, child: const SizedBox()),
          );
        },
      ),
    );
    ColoredBox box() => t.widget(find.byType(ColoredBox));
    expect(box().color, const Color(0xFFFAF5EC));
    brightness.value = Brightness.dark;
    await t.pump();
    expect(box().color, const Color(0xFF14100E));
  });

  testWidgets('filled button label stays white, outline stays brown', (t) async {
    for (final dark in [true, false]) {
      QC.dark = dark;
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              QButton(label: 'حفظ', onTap: () {}),
              QButton.outline(label: 'إلغاء', onTap: () {}),
            ],
          ),
        ),
      );
      Color? colorOf(String s) => t.widget<Text>(find.text(s)).style?.color;
      expect(colorOf('حفظ'), QC.white, reason: 'dark=$dark');
      expect(colorOf('إلغاء'), QC.brown, reason: 'dark=$dark');
    }
  });
}
