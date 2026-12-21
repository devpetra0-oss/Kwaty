import 'package:flutter/material.dart';
import '../design/q_kit.dart';

/// Bottom navigation exactly as in the design (Main.dc.html <nav>):
/// white, 84px, top border #EADFCF, active pill 56×30 #F3E9D9.
class BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _items = [
    (QI.home, 'الرئيسية'),
    (QI.bible, 'الكتاب'),
    (QI.music, 'ترانيم'),
    (QI.church, 'كنيستنا'),
    (QI.settings, 'المزيد'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Container(
      height: 84 + (bottomInset > 0 ? bottomInset - 10 : 0),
      decoration: BoxDecoration(
        color: QC.surface,
        border: Border(top: BorderSide(color: QC.border)),
      ),
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
      alignment: Alignment.topCenter,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (var i = 0; i < _items.length; i++) _item(i)],
      ),
    );
  }

  Widget _item(int i) {
    final active = i == currentIndex;
    final color = active ? QC.brown : QC.navIdle;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: _items[i].$2,
        child: GestureDetector(
          onTap: () => onTap(i),
          behavior: HitTestBehavior.opaque,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 56,
                height: 30,
                decoration: BoxDecoration(
                  color: active ? QC.tan : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: QIcon(
                  _items[i].$1,
                  size: 22,
                  color: color,
                  stroke: active ? 2 : 1.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _items[i].$2,
                style: QT.plex(
                  11.5,
                  w: active ? FontWeight.w700 : FontWeight.w500,
                  c: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
