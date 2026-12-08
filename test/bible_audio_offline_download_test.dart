import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lectio_divina/bible/bible_audio_offline.dart';

// Audit 8. 12. 2026 (N01–N03): životný cyklus sťahovania offline Biblie —
// prerušenie, súbežné zápisy manifestu, zrušenie.

const _base = 'https://test.invalid';

/// Server s knihou [chapters] kapitol; [chapterBody] vráti stream kapitoly.
http.Client Function() _server(
  int chapters,
  Stream<List<int>> Function(int chapter) chapterBody,
) {
  return () => MockClient.streaming((req, _) async {
    if (req.url.path == '/api/public/bible/audio/book') {
      final body = jsonEncode({
        'chapters': [
          for (var n = 1; n <= chapters; n++)
            {
              'chapter': n,
              'url': '$_base/audio/$n.mp3',
              'verses': [
                [1, 0.0],
              ],
            },
        ],
      });
      return http.StreamedResponse(Stream.value(utf8.encode(body)), 200);
    }
    final n = int.parse(req.url.pathSegments.last.split('.').first);
    return http.StreamedResponse(chapterBody(n), 200);
  });
}

Stream<List<int>> _ok(int _) => Stream.value(List.filled(100, 1));

List<String> _partFiles(Directory dir) => dir
    .listSync(recursive: true)
    .whereType<File>()
    .map((f) => f.path)
    .where((p) => p.endsWith('.part'))
    .toList();

void main() {
  late Directory dir;
  setUp(
    () async => dir = await Directory.systemTemp.createTemp('bible_audio_'),
  );
  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('stiahnutie knihy: kapitoly v manifeste, prežijú reštart', () async {
    final off = BibleAudioOffline.test(
      dir,
      client: _server(3, _ok),
      baseUrl: _base,
    );
    expect(await off.downloadBook('SSV', 'Mk'), BookDownloadStatus.done);
    expect(off.downloadedChapters('SSV', 'Mk'), 3);
    expect(off.bookBytes('SSV', 'Mk'), 300);

    final again = BibleAudioOffline.test(
      dir,
      client: _server(3, _ok),
      baseUrl: _base,
    );
    await again.init();
    expect(again.downloadedChapters('SSV', 'Mk'), 3);
    expect(again.chapter('SSV', 'Mk', 2), isNotNull);
  });

  test('N01: prerušené sťahovanie nenechá .part súbor', () async {
    Stream<List<int>> broken(int n) async* {
      yield List.filled(1024, 1);
      throw const SocketException('spojenie prerušené');
    }

    final off = BibleAudioOffline.test(
      dir,
      client: _server(2, broken),
      baseUrl: _base,
    );
    expect(await off.downloadBook('SSV', 'Mk'), BookDownloadStatus.offline);
    expect(off.downloadedChapters('SSV', 'Mk'), 0);
    expect(_partFiles(dir), isEmpty);
  });

  test(
    'N01: zvyšky po ukončení procesu zmaže štart aj mazanie knihy',
    () async {
      final book = Directory('${dir.path}/SSV/Mk')..createSync(recursive: true);
      File('${book.path}/1.mp3.part').writeAsBytesSync(List.filled(10, 1));
      final off = BibleAudioOffline.test(
        dir,
        client: _server(1, _ok),
        baseUrl: _base,
      );
      await off.init();
      expect(_partFiles(dir), isEmpty);

      File('${book.path}/2.mp3.part').writeAsBytesSync(List.filled(10, 1));
      await off.deleteBook('SSV', 'Mk');
      expect(_partFiles(dir), isEmpty);
      expect(book.existsSync(), isFalse);
    },
  );

  test('N02: súbežné zápisy manifestu nekolidujú', () async {
    final off = BibleAudioOffline.test(
      dir,
      client: _server(3, _ok),
      baseUrl: _base,
    );
    await off.downloadBook('SSV', 'Lk');
    for (var i = 0; i < 10; i++) {
      await Future.wait([
        off.deleteBook('SSV', 'Mt'),
        off.deleteBook('SSV', 'Jn'),
      ]);
    }
    // Sťahovanie jednej knihy počas mazania inej.
    final results = await Future.wait([
      off.downloadBook('SSV', 'Mk'),
      off.deleteBook('SSV', 'Lk').then((_) => BookDownloadStatus.done),
    ]);
    expect(results.first, BookDownloadStatus.done);
    expect(off.downloadedChapters('SSV', 'Mk'), 3);
    expect(off.downloadedChapters('SSV', 'Lk'), 0);

    final again = BibleAudioOffline.test(
      dir,
      client: _server(3, _ok),
      baseUrl: _base,
    );
    await again.init();
    expect(again.downloadedChapters('SSV', 'Mk'), 3);
    expect(again.downloadedChapters('SSV', 'Lk'), 0);
  });

  test('N03: zrušenie vráti cancelled, hotové kapitoly ostanú', () async {
    final off = BibleAudioOffline.test(
      dir,
      client: _server(3, _ok),
      baseUrl: _base,
    );
    void onChange() {
      if ((off.progressOf('SSV', 'Mk')?.done ?? 0) >= 1) {
        off.cancel('SSV', 'Mk');
      }
    }

    off.addListener(onChange);
    expect(await off.downloadBook('SSV', 'Mk'), BookDownloadStatus.cancelled);
    off.removeListener(onChange);
    expect(off.downloadedChapters('SSV', 'Mk'), 1);
  });

  test('zmazanie knihy počas jej sťahovania = cancelled, nie chyba', () async {
    final gate = Completer<void>();
    Stream<List<int>> slow(int n) async* {
      if (n == 2) await gate.future;
      yield List.filled(100, 1);
    }

    final off = BibleAudioOffline.test(
      dir,
      client: _server(3, slow),
      baseUrl: _base,
    );
    final download = off.downloadBook('SSV', 'Mk');
    while ((off.progressOf('SSV', 'Mk')?.done ?? 0) < 1) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await off.deleteBook('SSV', 'Mk');
    gate.complete();
    expect(await download, BookDownloadStatus.cancelled);
    expect(off.downloadedChapters('SSV', 'Mk'), 0);
    expect(_partFiles(dir), isEmpty);
  });
}
