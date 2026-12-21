import 'package:flutter_test/flutter_test.dart';
import 'package:quwwati/data/services/reading_db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    ReadingDb.factoryOverride = databaseFactoryFfi;
    ReadingDb.pathOverride = inMemoryDatabasePath;
  });

  test('reading position: last one wins overall, one per book', () async {
    await ReadingDb.setPosition(49, 5, 12);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await ReadingDb.setPosition(19, 23, 1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await ReadingDb.setPosition(49, 6, 3);
    final last = await ReadingDb.lastPosition();
    expect((last!.book, last.chapter, last.verse), (49, 6, 3));
    final ps = await ReadingDb.positionIn(19);
    expect((ps!.chapter, ps.verse), (23, 1));
  });

  test('finished chapters', () async {
    final before = ReadingDb.changes.value;
    await ReadingDb.setChapterRead(49, 1, true);
    await ReadingDb.setChapterRead(49, 2, true);
    await ReadingDb.setChapterRead(49, 2, true); // idempotent
    await ReadingDb.setChapterRead(1, 1, true);
    expect(await ReadingDb.readChapters(49), {1, 2});
    expect(await ReadingDb.readCounts(), {49: 2, 1: 1});
    await ReadingDb.setChapterRead(49, 1, false);
    expect(await ReadingDb.readChapters(49), {2});
    expect(ReadingDb.changes.value, greaterThan(before));
  });

  test('bookmarks with notes, newest first', () async {
    expect(
      await ReadingDb.toggleBookmark(52, 3, 16, 'لأنه هكذا أحب الله العالم'),
      isTrue,
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await ReadingDb.addBookmark(19, 23, 1, 'الرب راعي');
    await ReadingDb.setBookmarkNote(52, 3, 16, '  افتكرها  ');
    final all = await ReadingDb.bookmarks();
    expect(all.map((b) => b.book), [19, 52]);
    expect(all.last.note, 'افتكرها');
    expect(all.last.newTestament, isTrue);
    expect(await ReadingDb.bookmarkedVerses(52, 3), {16});
    expect(await ReadingDb.toggleBookmark(52, 3, 16, ''), isFalse);
    expect(await ReadingDb.isBookmarked(52, 3, 16), isFalse);
  });

  test('highlights', () async {
    await ReadingDb.setHighlight(49, 5, 3, true);
    await ReadingDb.setHighlight(49, 5, 4, true);
    await ReadingDb.setHighlight(49, 5, 3, false);
    expect(await ReadingDb.highlightedVerses(49, 5), {4});
  });
}
