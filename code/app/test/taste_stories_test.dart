import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mates_app/core/api/api_client.dart';
import 'package:mates_app/core/theme.dart';
import 'package:mates_app/features/auth/auth_controller.dart';
import 'package:mates_app/features/auth/auth_repository.dart';
import 'package:mates_app/features/stories/taste_story_screen.dart';
import 'package:mates_app/features/stories/story_widgets.dart';
import 'package:mates_app/features/stories/plot_twist_screen.dart';

Map<String, dynamic> sampleStory() => {
  'personality': 'The multiverse main character',
  'vibe': {
    'id': 'open',
    'title': 'In an open relationship with genres',
    'line': 'Commitment? Yes. To having range.',
  },
  'settings': {'vibe': 'open'},
  'total': 19,
  'counts': {'music': 8, 'movie': 5, 'book': 6},
  'genreCount': 7,
  'roast': 'A song for the mood, a film for the aesthetic, a book to explain why. Subtle.',
  'topGenres': [
    {'label': 'indie', 'count': 4},
  ],
  'topCreators': [],
  'recent': [],
  'replay': null,
};

class StoryClient extends ApiClient {
  List<int>? submitted;
  bool reveal = false;
  String vibe = 'open';
  @override
  Future<Map<String, dynamic>> get(String path) async {
    if (path == '/me/taste-story')
      return sampleStory()..['settings'] = {'vibe': vibe};
    if (path == '/me/taste-capsules') return {'items': []};
    return {
      'round': {'id': 'round-1', 'number': 1},
      'questions': [
        for (var i = 0; i < 3; i++)
          {
            'prompt': 'Question $i',
            'options': ['Choice $i-A', 'Choice $i-B', 'Choice $i-C'],
          },
      ],
      'mine': submitted,
      'partnerReady': false,
      'reveal': reveal
          ? {
              'same': 2,
              'title': 'Enough in common. Enough to argue about.',
              'answers': [],
              'shared': [],
              'wildcards': [],
              'challenge': 'Trade a comfort favourite.',
              'disclaimer':
                  'A conversation game, not a compatibility prediction.',
            }
          : null,
    };
  }

  @override
  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    vibe = body!['vibe'] as String;
    return {};
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (path.endsWith('/answers'))
      submitted = (body!['answers'] as List).cast<int>();
    return {'ok': true};
  }
}

Widget host(Widget child, StoryClient client) => ProviderScope(
  overrides: [
    authRepositoryProvider.overrideWithValue(AuthRepository(client: client)),
  ],
  child: MaterialApp(theme: buildDarkTheme(), home: child),
);
void main() {
  testWidgets('Wrapped fits a narrow viewport and status edits persist', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = StoryClient();
    await tester.pumpWidget(host(const TasteStoryScreen(), client));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('The multiverse main character'), findsOneWidget);
    await tester.ensureVisible(find.text('Married to repeat'));
    await tester.tap(find.text('Married to repeat'));
    await tester.pumpAndSettle();
    expect(client.vibe, 'married');
    expect(tester.takeException(), isNull);
  });
  testWidgets('blind game requires three choices and locks answers', (
    tester,
  ) async {
    final client = StoryClient();
    await tester.pumpWidget(
      host(const PlotTwistScreen(matchId: 'match'), client),
    );
    await tester.pumpAndSettle();
    final lock = find.widgetWithText(FilledButton, 'Lock my three picks');
    expect(tester.widget<FilledButton>(lock).onPressed, isNull);
    for (var i = 0; i < 3; i++) {
      await tester.ensureVisible(find.text('Choice $i-B'));
      await tester.tap(find.text('Choice $i-B'));
      await tester.pump();
    }
    await tester.ensureVisible(lock);
    await tester.tap(lock);
    await tester.pumpAndSettle();
    expect(client.submitted, [1, 1, 1]);
    expect(
      find.text('Your picks are locked. Waiting for their plot twist.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('reveal returns an editable opener without sending', (
    tester,
  ) async {
    final client = StoryClient()..reveal = true;
    String? draft;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                draft = await Navigator.push<String>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PlotTwistScreen(matchId: 'match'),
                  ),
                );
              },
              child: const Text('Open game'),
            ),
          ),
        ),
        client,
      ),
    );
    await tester.tap(find.text('Open game'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Use this as a chat opener'));
    await tester.tap(find.text('Use this as a chat opener'));
    await tester.pumpAndSettle();
    expect(draft, contains('Trade a comfort favourite.'));
    expect(client.submitted, isNull);
  });
  testWidgets('Wrapped card renders to PNG', (tester) async {
    final font = File('/System/Library/Fonts/Supplemental/Arial.ttf');
    if (font.existsSync()) {
      final loader = FontLoader('PreviewSans')
        ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
      await tester.runAsync(() => loader.load());
    }
    final key = GlobalKey();
    tester.view.physicalSize = const Size(440, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'PreviewSans'),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: RepaintBoundary(
                key: key,
                child: StoryHero(story: sampleStory()),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      expect(bytes!.lengthInBytes, greaterThan(1000));
      final output = Platform.environment['STORY_PREVIEW_PATH'];
      if (output != null)
        await File(output).writeAsBytes(bytes.buffer.asUint8List());
    });
  });
}
