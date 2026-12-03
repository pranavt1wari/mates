import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/page_shell.dart';
import '../auth/auth_controller.dart';
import 'story_widgets.dart';

class PlotTwistScreen extends ConsumerStatefulWidget {
  const PlotTwistScreen({super.key, required this.matchId});
  final String matchId;
  @override
  ConsumerState<PlotTwistScreen> createState() => _PlotTwistState();
}

class _PlotTwistState extends ConsumerState<PlotTwistScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _data;
  List<int?> _choices = [null, null, null];
  Timer? _timer;
  bool _busy = false, _fetching = false, _active = true;
  String? _error;
  String get _base => '/matches/${widget.matchId}/plot-twist';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_active && !_busy) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) _load();
  }

  Future<void> _load() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final data = await ref.read(authRepositoryProvider).client.get(_base);
      if (!mounted) return;
      setState(() {
        if ((data['round'] as Map?)?['id'] != (_data?['round'] as Map?)?['id']) {
          _choices = [null, null, null];
        }
        if (data['mine'] != null) _choices = (data['mine'] as List).cast<int>();
        _data = data;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _data = null;
        });
      }
    } finally {
      _fetching = false;
    }
  }

  Future<void> _submit({bool start = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .client
          .post(
            start ? _base : '$_base/answers',
            body: start
                ? null
                : {
                    'roundId': (_data!['round'] as Map)['id'],
                    'answers': _choices,
                  },
          );
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final reveal = d?['reveal'] as Map?;
    final locked = d?['mine'] != null;
    final qs = d?['questions'] as List? ?? [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('The Plot Twist'),
        actions: [
          IconButton(
            tooltip: 'Refresh round',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageShell(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                StoryPanel(
                  color: storyPink,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MATES / BLIND CHEMISTRY CHECK',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w800,
                          color: storyInk,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Less “hey”.\nMore plot.',
                        style: TextStyle(
                          fontSize: 46,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -2,
                          color: storyInk,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Three choices. Both lock in. Then the reveal. No peeking, no changing your answer to impress them.',
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  TextButton(onPressed: _load, child: const Text('Try again')),
                ],
                if (d == null && _error == null)
                  const Center(child: CircularProgressIndicator()),
                if (d != null && d['round'] == null) ...[
                  const Text(
                    'Invite your match to open The Plot Twist in this conversation. Your answers stay hidden until both of you submit.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : () => _submit(start: true),
                    child: const Text('Start the plot'),
                  ),
                ],
                if (d != null && d['round'] != null && reveal == null) ...[
                  Text(
                    'ROUND ${(d['round'] as Map)['number']}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    locked
                        ? 'Your picks are locked. Waiting for their plot twist.'
                        : d['partnerReady'] == true
                        ? 'They locked in. Your move.'
                        : 'Pick honestly. They can’t see your answers yet.',
                  ),
                  const SizedBox(height: 20),
                  for (var i = 0; i < qs.length; i++)
                    StoryPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '0${i + 1}',
                            style: const TextStyle(
                              color: storyLime,
                              fontSize: 12,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            qs[i]['prompt'] as String,
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (
                            var j = 0;
                            j < (qs[i]['options'] as List).length;
                            j++
                          )
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: _choices[i] == j
                                        ? storyLime
                                        : Colors.transparent,
                                    foregroundColor: _choices[i] == j
                                        ? storyInk
                                        : Colors.white,
                                    disabledForegroundColor: _choices[i] == j
                                        ? storyInk
                                        : Colors.white60,
                                    side: BorderSide(
                                      color: _choices[i] == j
                                          ? storyLime
                                          : Colors.white24,
                                    ),
                                    padding: const EdgeInsets.all(16),
                                  ),
                                  onPressed: locked || _busy
                                      ? null
                                      : () => setState(() => _choices[i] = j),
                                  child: Text(
                                    qs[i]['options'][j] as String,
                                    textAlign: TextAlign.left,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (!locked)
                    FilledButton.icon(
                      onPressed: _busy || _choices.contains(null)
                          ? null
                          : () => _submit(),
                      icon: const Icon(Icons.lock_outline),
                      label: const Text('Lock my three picks'),
                    ),
                ],
                if (reveal != null) ...[
                  StoryPanel(
                    color: storyLime,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'THE REVEAL',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 2,
                            color: storyInk,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          reveal['title'] as String,
                          style: const TextStyle(
                            fontSize: 34,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            color: storyInk,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '${reveal['same']}/3 shared instincts. The differences are where the conversation starts.',
                        ),
                      ],
                    ),
                  ),
                  for (final answer in reveal['answers'] as List)
                    StoryPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            answer['same'] == true
                                ? 'SAME ENERGY'
                                : 'PLOT TWIST',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1.5,
                              color: answer['same'] == true
                                  ? storyLime
                                  : storyPink,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            answer['prompt'] as String,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('You: ${answer['mine']}'),
                          Text('Them: ${answer['theirs']}'),
                        ],
                      ),
                    ),
                  StoryPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'YOUR SHARED LORE',
                          style: TextStyle(
                            color: storyLime,
                            fontSize: 11,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if ((reveal['shared'] as List).isEmpty)
                          const Text(
                            'No exact shared favourite is visible yet. Time to trade one.',
                          ),
                        for (final item in reveal['shared'] as List)
                          Text(
                            '${item['label']} · ${item['domain']}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        const SizedBox(height: 18),
                        for (final item in reveal['wildcards'] as List)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              '${item['from'] == 'you' ? 'Your wildcard' : 'Their wildcard'}: ${item['label']}',
                            ),
                          ),
                        const Text(
                          'Only favourites marked Full in privacy settings appear here.',
                          style: TextStyle(fontSize: 12, color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                  StoryPanel(
                    color: storyPink,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'THE SIDE QUEST',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 2,
                            color: storyInk,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          reveal['challenge'] as String,
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: storyInk,
                          ),
                        ),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: () => Navigator.pop(
                            context,
                            'Our Plot Twist: ${reveal['title']} ${reveal['challenge']}',
                          ),
                          child: const Text('Use this as a chat opener'),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Opens an editable draft. You choose when to send.',
                        ),
                      ],
                    ),
                  ),
                  Text(reveal['disclaimer'] as String),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _submit(start: true),
                    child: const Text('Start the next round'),
                  ),
                ],
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
