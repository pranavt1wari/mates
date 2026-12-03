import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mates_app/core/api/api_client.dart';
import 'package:mates_app/core/theme.dart';
import 'package:mates_app/features/auth/auth_controller.dart';
import 'package:mates_app/features/auth/auth_repository.dart';
import 'package:mates_app/features/taste/taste_models.dart';
import 'package:mates_app/features/taste/taste_quiz_screen.dart';

class QuizClient extends ApiClient {
  int count = 0;
  final answers = <int>[];
  Map<String, dynamic> q(int n) => {
    'prompt': 'Complete the song title: “Midnight _____”',
    'kind': 'NAME THAT TRACK',
    'options': ['Rain', 'Summer', 'Ocean', 'Golden'],
  };
  @override
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (path == '/me/music-quiz')
      return {
        'id': 'run',
        'artist': 'Taylor Swift',
        'question': q(0),
        'seconds': 25,
      };
    answers.add(body!['answer'] as int);
    count++;
    return {
      'correct': 0,
      'selected': body['answer'],
      'explanation': '“Midnight Rain” · Midnights',
      'index': count,
      'question': count == 5 ? null : q(count),
      'seconds': 25,
      'score': count == 5 ? 80 : null,
      'power': {
        'score': 80,
        'artists': 1,
        'best': [
          {'artist': 'Taylor Swift', 'score': 80},
        ],
      },
    };
  }
}

void main() {
  testWidgets(
    'quiz fits a small phone, records timeouts, reveals answers and completes',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final font = File('/System/Library/Fonts/Supplemental/Arial.ttf');
      if (font.existsSync()) {
        final loader = FontLoader('PreviewSans')..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
        await tester.runAsync(() => loader.load());
      }
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await tester.runAsync(() => icons.load());
      final client = QuizClient();
      final capture = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              AuthRepository(client: client),
            ),
          ],
          child: MaterialApp(
            theme: buildDarkTheme().copyWith(
              textTheme: buildDarkTheme().textTheme.apply(
                fontFamily: 'PreviewSans',
              ),
              primaryTextTheme: buildDarkTheme().primaryTextTheme.apply(
                fontFamily: 'PreviewSans',
              ),
              filledButtonTheme: const FilledButtonThemeData(
                style: ButtonStyle(
                  textStyle: WidgetStatePropertyAll(
                    TextStyle(fontFamily: 'PreviewSans'),
                  ),
                ),
              ),
            ),
            home: RepaintBoundary(
              key: capture,
              child: TasteQuizScreen(
                now: () => tester.binding.clock.now(),
                item: const TasteItem(
                  key: 'itunes:artist:159260351',
                  label: 'Taylor Swift',
                ),
                domain: TasteDomain.music,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary =
            capture.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final path = Platform.environment['QUIZ_PREVIEW_PATH'];
        if (path != null) { await File(path).writeAsBytes(bytes!.buffer.asUint8List()); }
        image.dispose();
      });
      await tester.ensureVisible(find.text('Let’s hear it  ↗'));
      await tester.tap(find.text('Let’s hear it  ↗'));
      await tester.pumpAndSettle();
      expect(find.text('Rain'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 26));
      await tester.pump();
      expect(client.answers, [-1]);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      for (var i = 1; i < 5; i++) {
        await tester.ensureVisible(find.text('Rain'));
        await tester.tap(find.text('Rain'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
      }
      expect(find.text('ROUND COMPLETE'), findsOneWidget);
      expect(
        find.text('4 / 5 correct · Saved to your profile'),
        findsOneWidget,
      );
      expect(client.answers, [-1, 0, 0, 0, 0]);
      expect(tester.takeException(), isNull);
    },
  );
}
