import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/bible_audio.dart';

void main() {
  const base = 'https://margerges-church.com/MGH/dbBible/Bible/';
  test('maps app book ids to the old recordings', () {
    expect(BibleAudio.url(1, 1), '${base}Old_Testament/1_Genesis/Gen_01.mp3');
    expect(
      BibleAudio.url(19, 150),
      '${base}Old_Testament/19_Psalms/Ps_150.mp3',
    );
    expect(
      BibleAudio.url(31, 1),
      '${base}Old_Testament/31_Obadiah/Obadiah_1.mp3',
    );
    expect(BibleAudio.url(49, 5), '${base}New_Testament/1_Matthew/Mt_05.mp3');
    expect(
      BibleAudio.url(75, 22),
      '${base}New_Testament/27_Revelation/Rev_22.mp3',
    );
  });
  test('deuterocanonical books have no recording', () {
    for (var id = 40; id <= 48; id++) {
      expect(BibleAudio.url(id, 1), isNull);
    }
  });
}
