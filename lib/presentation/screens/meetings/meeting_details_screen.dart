import 'package:flutter/material.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import 'meetings_common.dart';

/// MeetingDetails.dc.html — اجتماع جديد · تفاصيل الاجتماع (step 1 of 3)
class MeetingDetailsScreen extends StatefulWidget {
  const MeetingDetailsScreen({super.key});
  @override
  State<MeetingDetailsScreen> createState() => _MeetingDetailsScreenState();
}

class _MeetingDetailsScreenState extends State<MeetingDetailsScreen> {
  final d = MeetingDraft.instance;
  late final _name = TextEditingController(text: d.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final r = await showDatePicker(
      context: context,
      initialDate: d.date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (r != null) d.update(() => d.date = r);
  }

  Future<void> _pickTime() async {
    final r = await showTimePicker(context: context, initialTime: d.time);
    if (r != null) d.update(() => d.time = r);
  }

  /// Opened from «تعديل» on the hymns list → just go back to it.
  bool get _editOnly {
    final a = ModalRoute.of(context)?.settings.arguments;
    return a is Map && a['edit'] == true;
  }

  void _next() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      qToast(context, 'اكتب اسم الاجتماع');
      return;
    }
    d.update(() {
      d.name = name;
      if (!_editOnly) d.addingMore = d.hymns.isNotEmpty;
    });
    if (_editOnly) {
      Navigator.of(context).pop();
    } else if (d.hymns.isNotEmpty) {
      Navigator.of(context).pushNamed(Routes.meetingNew);
    } else {
      Navigator.of(context).pushNamed(Routes.hymnPicker);
    }
  }

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: d.editing == null ? 'اجتماع جديد' : 'تعديل الاجتماع',
            subtitle: 'تفاصيل الاجتماع',
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: d,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const StepBar(current: 1),
                    const SizedBox(height: 16),
                    _labeled(
                      _label('اسم الاجتماع'),
                      _box(
                        child: _input(
                          _name,
                          'مثلاً: اجتماع شباب الجمعة',
                          bold: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _labeled(
                      _label('نوع الاجتماع'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < MeetingDraft.types.length; i++)
                            _typeChip(i),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _labeled(
                            _label('التاريخ'),
                            _pickerButton(MI.calendar, d.dateText, _pickDate),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 130,
                          child: _labeled(
                            _label('الوقت'),
                            _pickerButton(MI.clock, d.timeText, _pickTime),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _labeled(
                      _label('لون الاجتماع'),
                      Row(
                        children: [
                          for (
                            var i = 0;
                            i < MeetingDraft.colors.length;
                            i++
                          ) ...[
                            if (i > 0) const SizedBox(width: 12),
                            _swatch(i),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          MBottomBar(
            top: 16,
            shadowAlpha: 0.06,
            child: MNextButton(
              label: _editOnly
                  ? 'تمام، ارجع للترانيم'
                  : d.hymns.isEmpty
                  ? 'التالي: اختار الترانيم'
                  : 'التالي: رتّب الترانيم',
              onTap: _next,
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String t, {bool optional = false}) => Text.rich(
    TextSpan(
      text: t,
      style: QT.plex(14, w: FontWeight.w600),
      children: [
        if (optional)
          TextSpan(
            text: ' (اختياري)',
            style: QT.plex(14, c: QC.muted),
          ),
      ],
    ),
  );

  Widget _labeled(Widget label, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [label, const SizedBox(height: 8), child],
  );

  Widget _box({
    required Widget child,
    double height = 52,
    EdgeInsets? padding,
  }) => Container(
    height: height,
    width: double.infinity,
    padding: padding ?? const EdgeInsets.symmetric(horizontal: 16),
    alignment: AlignmentDirectional.centerStart,
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: QC.border, width: 1.5),
    ),
    child: child,
  );

  Widget _input(
    TextEditingController c,
    String hint, {
    bool bold = false,
    bool multiline = false,
  }) => TextField(
    controller: c,
    maxLines: multiline ? null : 1,
    expands: multiline,
    textAlignVertical: multiline ? TextAlignVertical.top : null,
    style: QT.plex(15, w: bold ? FontWeight.w600 : FontWeight.w400),
    cursorColor: QC.brown,
    decoration: InputDecoration(
      isCollapsed: true,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      hintText: hint,
      hintStyle: QT.plex(15, c: QC.faint),
    ),
  );

  Widget _pickerButton(String icon, String text, VoidCallback onTap) => QTap(
    radius: 14,
    onTap: onTap,
    child: _box(
      child: Row(
        children: [
          QIcon(icon, size: 18, color: QC.text),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: QT.plex(15),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _typeChip(int i) {
    final on = d.typeIndex == i;
    return QTap(
      radius: 999,
      onTap: () => d.update(() => d.typeIndex = i),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: on ? QC.brown : QC.surface,
          borderRadius: BorderRadius.circular(999),
          border: on ? null : Border.all(color: QC.border),
        ),
        alignment: Alignment.center,
        child: Text(
          MeetingDraft.types[i],
          style: QT.plex(13, w: FontWeight.w600, c: on ? QC.white : QC.text),
        ),
      ),
    );
  }

  Widget _swatch(int i) {
    final on = d.colorIndex == i;
    final c = MeetingDraft.colors[i];
    return Semantics(
      button: true,
      selected: on,
      label: 'لون ${ar(i + 1)}',
      child: GestureDetector(
        onTap: () => d.update(() => d.colorIndex = i),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: on ? Border.all(color: QC.white, width: 3) : null,
            boxShadow: on ? [BoxShadow(color: c, spreadRadius: 2)] : null,
          ),
        ),
      ),
    );
  }
}
