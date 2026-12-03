import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/page_shell.dart';
import '../auth/auth_controller.dart';
import 'story_widgets.dart';
import 'save_card.dart';

class TasteStoryScreen extends ConsumerStatefulWidget {
  const TasteStoryScreen({super.key});
  @override
  ConsumerState<TasteStoryScreen> createState() => _TasteStoryState();
}

class _TasteStoryState extends ConsumerState<TasteStoryScreen> {
  final _card = GlobalKey();
  Map<String, dynamic>? _story;
  List<dynamic> _capsules = [];
  String? _error;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final api = ref.read(authRepositoryProvider).client;
      final story = await api.get('/me/taste-story');
      final capsules = await api.get('/me/taste-capsules');
      if (mounted) {
        setState(() {
          _story = story;
          _capsules = capsules['items'] as List;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _act(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null || !saveCard(bytes.buffer.asUint8List())) {
        throw StateError('Use Copy recap on this device.');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your Wrapped card is ready in Downloads.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _date(dynamic value) {
    final d = DateTime.tryParse('$value')?.toLocal();
    return d == null
        ? 'Saved era'
        : '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = _story;
    return Scaffold(
      appBar: AppBar(title: const Text('Your taste. Your lore.')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: PageShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    TextButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  ],
                  if (s == null && _error == null)
                    const Center(child: CircularProgressIndicator()),
                  if (s != null) ...[
                    RepaintBoundary(
                      key: _card,
                      child: StoryHero(story: s),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (kIsWeb)
                          FilledButton.icon(
                            onPressed: _busy ? null : _export,
                            icon: const Icon(Icons.download),
                            label: const Text('Save card as PNG'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(
                                text:
                                    'MATES Taste Wrapped\n${s['personality']}\n${(s['vibe'] as Map)['title']}\n${s['total']} saved favourites.\n${s['roast']}\nBased on saved MATES favourites, not streaming history.',
                              ),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Recap copied.')),
                              );
                            }
                          },
                          icon: const Icon(Icons.copy),
                          label: const Text('Copy recap'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'YOUR TASTE RELATIONSHIP',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'A playful music-taste status. Pick your mood, or let your favourites suggest one.',
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final entry in {
                          'auto': 'Surprise me',
                          'married': 'Married to repeat',
                          'open': 'Open relationship with genres',
                          'situationship': 'It’s a situationship',
                          'heartbreak': 'Heartbreak era',
                          'discovery': 'Ready for a new obsession',
                        }.entries)
                          ChoiceChip(
                            label: Text(entry.value),
                            selected:
                                (s['settings'] as Map)['vibe'] == entry.key,
                            onSelected: _busy
                                ? null
                                : (_) => _act(() async {
                                    await ref
                                        .read(authRepositoryProvider)
                                        .client
                                        .patch(
                                          '/me/taste-story',
                                          body: {'vibe': entry.key},
                                        );
                                  }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    StoryPanel(
                      color: storyPink,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'THE AFFECTIONATE ROAST',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 2,
                              fontWeight: FontWeight.w800,
                              color: storyInk,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            s['roast'] as String,
                            style: const TextStyle(
                              fontSize: 25,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: storyInk,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'For the bit. Not a personality diagnosis.',
                          ),
                        ],
                      ),
                    ),
                    StoryPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'THE RECEIPTS',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 2,
                              color: storyLime,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '${s['total']} favourites. ${s['genreCount']} genre tags.',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if ((s['topGenres'] as List).isEmpty)
                            const Text(
                              'Genre tags appear when your saved favourites include them.',
                            ),
                          for (final g in s['topGenres'] as List)
                            Text('${g['label']} · ${g['count']} saved picks'),
                          if ((s['topCreators'] as List).isNotEmpty) ...[
                            const SizedBox(height: 16),
                            const Text(
                              'MOST REPRESENTED CREATORS',
                              style: TextStyle(fontSize: 11, color: storyLime),
                            ),
                            for (final c in s['topCreators'] as List)
                              Text('${c['label']} · ${c['count']} picks'),
                          ],
                          const SizedBox(height: 16),
                          const Text(
                            'LATEST ADDITIONS',
                            style: TextStyle(fontSize: 11, color: storyLime),
                          ),
                          for (final i in s['recent'] as List)
                            Text('${i['label']} · ${i['domain']}'),
                          if (s['total'] == 0)
                            const Text(
                              'Add music, films or books in Taste to start your story.',
                            ),
                        ],
                      ),
                    ),
                    StoryPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'REPLAY CAPSULE',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 2,
                              color: storyPink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Keep the era. Watch the plot change.',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (s['replay'] == null)
                            const Text(
                              'Save your first capsule. Come back after your taste changes to see your new obsessions and retired favourites.',
                            )
                          else ...[
                            Text(
                              'Since ${_date((s['replay'] as Map)['since'])}',
                            ),
                            Text(
                              '${((s['replay'] as Map)['added'] as List).length} new obsessions · ${((s['replay'] as Map)['removed'] as List).length} retired favourites',
                            ),
                            for (final i
                                in ((s['replay'] as Map)['added'] as List).take(
                                  3,
                                ))
                              Text('+ ${i['label']}'),
                            for (final i
                                in ((s['replay'] as Map)['removed'] as List)
                                    .take(3))
                              Text('− ${i['label']}'),
                          ],
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _busy || s['total'] == 0
                                ? null
                                : () => _act(() async {
                                    await ref
                                        .read(authRepositoryProvider)
                                        .client
                                        .post('/me/taste-capsules');
                                  }),
                            child: const Text('Save this era'),
                          ),
                          const Text(
                            'Private to you. Your latest 12 capsules are kept.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    for (final capsule in _capsules)
                      Card(
                        child: ListTile(
                          title: Text(
                            (capsule['snapshot'] as Map)['personality']
                                as String,
                          ),
                          subtitle: Text(_date(capsule['createdAt'])),
                          onTap: () => showDialog<void>(
                            context: context,
                            builder: (context) => Dialog(
                              child: SingleChildScrollView(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      StoryHero(
                                        story: Map<String, dynamic>.from(
                                          capsule['snapshot'] as Map,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Close'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete capsule',
                            onPressed: _busy
                                ? null
                                : () => _act(() async {
                                    await ref
                                        .read(authRepositoryProvider)
                                        .client
                                        .delete(
                                          '/me/taste-capsules/${capsule['id']}',
                                        );
                                  }),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                      ),
                    const SizedBox(height: 28),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
