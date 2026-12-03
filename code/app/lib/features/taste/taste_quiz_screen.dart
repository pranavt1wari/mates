import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../auth/auth_controller.dart';
import 'taste_models.dart';
import 'music_power_card.dart';

class TasteQuizScreen extends ConsumerStatefulWidget {
  const TasteQuizScreen({
    super.key,
    required this.item,
    required this.domain,
    this.now,
  });
  final TasteItem item;
  final TasteDomain domain;
  final DateTime Function()? now;
  @override
  ConsumerState<TasteQuizScreen> createState() => _TasteQuizState();
}

class _TasteQuizState extends ConsumerState<TasteQuizScreen> {
  static const ink = Color(0xff24221f),
      cream = Color(0xfff6f3e9),
      lime = Color(0xffd9f98a),
      orange = Color(0xffef7951);
  Map<String, dynamic>? _run, _question, _reveal, _result;
  final _review = <Map<String, dynamic>>[];
  int _index = 0, _seconds = 25;
  int? _pending;
  bool _busy = false;
  String? _error;
  Timer? _timer;
  DateTime? _deadline;
  DateTime get _now => widget.now?.call() ?? DateTime.now();
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _clock(int seconds) {
    _timer?.cancel();
    _seconds = seconds;
    _deadline = _now.add(Duration(seconds: seconds));
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      final remaining = (_deadline!.difference(_now).inMilliseconds / 1000)
          .ceil()
          .clamp(0, 25);
      if (remaining != _seconds) setState(() => _seconds = remaining);
      if (remaining == 0 && !_busy && _reveal == null) {
        _timer?.cancel();
        _answer(-1);
      }
    });
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final run = await ref
          .read(authRepositoryProvider)
          .client
          .post(
            '/me/music-quiz',
            body: {'key': widget.item.key, 'name': widget.item.label},
          );
      if (!mounted) return;
      setState(() {
        _run = run;
        _question = run['question'];
        _index = 0;
        _result = null;
        _review.clear();
        _busy = false;
      });
      _clock(run['seconds'] as int);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is ApiException
              ? e.message
              : 'Could not load this round. Please retry.';
          _busy = false;
        });
      }
    }
  }

  Future<void> _answer(int choice) async {
    if (_busy || _reveal != null) return;
    _timer?.cancel();
    setState(() {
      _busy = true;
      _pending = choice;
      _error = null;
    });
    try {
      final data = await ref
          .read(authRepositoryProvider)
          .client
          .post(
            '/me/music-quiz/${_run!['id']}/answer',
            body: {'index': _index, 'answer': choice},
          );
      if (!mounted) return;
      HapticFeedback.selectionClick();
      _review.add({...data, 'prompt': _question!['prompt']});
      setState(() {
        _reveal = data;
        _busy = false;
      });
      if (data['score'] != null) ref.invalidate(musicPowerProvider);
      final received = _now;
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      if (!mounted) return;
      setState(() {
        _reveal = null;
        _pending = null;
        _index = data['index'];
        if (data['score'] != null) {
          _result = data;
        } else {
          _question = data['question'];
        }
      });
      if (_result == null) {
        _clock(
          ((data['seconds'] as num).toInt() -
                  _now.difference(received).inSeconds)
              .clamp(0, 25),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is ApiException
              ? e.message
              : 'Connection interrupted. Retry to save your answer.';
          _busy = false;
        });
      }
    }
  }

  Widget _label(String text) => Text(
    text,
    style: const TextStyle(
      color: ink,
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 2,
    ),
  );
  Widget _button(String text, VoidCallback? action) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: action,
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: cream,
        padding: const EdgeInsets.symmetric(vertical: 19),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      brightness: Brightness.light,
      textTheme: Theme.of(context).textTheme
          .apply(bodyColor: ink, displayColor: ink),
    ),
    child: Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        backgroundColor: cream,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        title: _label('MATES / MUSIC POWER'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedSwitcher(
                    duration: Duration(
                      milliseconds: MediaQuery.disableAnimationsOf(context)
                          ? 0
                          : 320,
                    ),
                    switchInCurve: Curves.easeOutCubic,
                    child: KeyedSubtree(
                      key: ValueKey(
                        _result != null
                            ? 'result'
                            : _run == null
                            ? 'intro'
                            : 'q$_index',
                      ),
                      child: _result != null
                          ? _results()
                          : _run == null
                          ? _intro()
                          : _round(),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: Column(
                        children: [
                          Text(
                            _error!,
                            style: const TextStyle(color: Color(0xffa33728)),
                          ),
                          const SizedBox(height: 12),
                          _button(
                            'Try again',
                            _busy
                                ? null
                                : () => _run == null
                                      ? _start()
                                      : _answer(_pending ?? -1),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  Widget _intro() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 16),
      _label('THE FAN CHECK'),
      const SizedBox(height: 14),
      const Text(
        'On repeat.\nOn record.',
        style: TextStyle(
          fontSize: 54,
          height: .98,
          letterSpacing: -3,
          fontWeight: FontWeight.w900,
          color: ink,
        ),
      ),
      const SizedBox(height: 28),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: orange,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.album_rounded, size: 88, color: ink),
                const Spacer(),
                Transform.rotate(
                  angle: -.12,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: lime,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: _label('NO SKIPS.'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              widget.item.label,
              style: const TextStyle(
                color: ink,
                fontSize: 32,
                height: 1.1,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'The songs. The records. Your memory.',
              style: TextStyle(color: ink, fontSize: 15),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      const Text(
        '5 questions · 25 seconds each',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      const Text(
        'Complete real song titles and match tracks to releases. Every correct answer earns 20 points. Your best rounds build your profile’s Music Power.',
        style: TextStyle(fontSize: 15, height: 1.6),
      ),
      const SizedBox(height: 24),
      _button(
        _busy ? 'Finding your tracks…' : 'Let’s hear it  ↗',
        _busy ? null : _start,
      ),
      const SizedBox(height: 14),
      const Text(
        'Based on catalog facts, not listening history. Catalog coverage varies by artist.',
        style: TextStyle(fontSize: 12, color: Color(0xff726d64), height: 1.5),
      ),
    ],
  );
  Widget _round() {
    final options = (_question!['options'] as List).cast<String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _run!['artist'],
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: _seconds <= 5 ? orange : lime,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                '${_seconds}s',
                semanticsLabel: '$_seconds seconds remaining',
                style: const TextStyle(color: ink, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: Container(
                  height: 5,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    color: i <= _index ? ink : ink.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 32),
        _label('${_index + 1} / 5  ·  ${_question!['kind']}'),
        const SizedBox(height: 16),
        Text(
          _question!['prompt'],
          style: const TextStyle(
            fontSize: 30,
            height: 1.2,
            fontWeight: FontWeight.w800,
            letterSpacing: -.9,
          ),
        ),
        const SizedBox(height: 28),
        for (var i = 0; i < options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: _reveal?['correct'] == i
                    ? lime
                    : (_reveal != null && _pending == i
                          ? const Color(0xfff4c3ae)
                          : Colors.white),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _pending == i ? ink : const Color(0xffe5e0d5),
                  width: _pending == i ? 2 : 1,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _busy || _reveal != null || _error != null
                      ? null
                      : () => _answer(i),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Text(
                          String.fromCharCode(65 + i),
                          style: const TextStyle(
                            color: Color(0xff817b70),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            options[i],
                            style: const TextStyle(
                              color: ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (_reveal?['correct'] == i)
                          const Icon(Icons.check_circle_rounded, color: ink),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Text(
          _reveal != null
              ? (_reveal!['selected'] == _reveal!['correct']
                    ? 'Right on. You know this one.'
                    : _reveal!['selected'] == -1
                    ? 'Time’s up — here’s the answer.'
                    : 'One for your next listening session.')
              : _busy
              ? 'Saving your answer…'
              : 'Trust your first instinct.',
          style: const TextStyle(fontSize: 14, color: ink),
        ),
      ],
    );
  }

  Widget _results() {
    final score = _result!['score'] as int;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('ROUND COMPLETE'),
        const SizedBox(height: 16),
        Text(
          score == 100
              ? 'No skips.\nAll knowledge.'
              : score >= 60
              ? 'You know\nyour records.'
              : 'A new era\nto explore.',
          style: const TextStyle(
            fontSize: 44,
            height: 1.05,
            fontWeight: FontWeight.w900,
            letterSpacing: -2,
          ),
        ),
        const SizedBox(height: 28),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: lime,
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('${_run!['artist']} · ROUND SCORE'),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: score.toDouble()),
                duration: Duration(
                  milliseconds: MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : 900,
                ),
                builder: (_, value, _) => Text(
                  '${value.round()}',
                  style: const TextStyle(
                    fontSize: 100,
                    height: 1.2,
                    letterSpacing: -6,
                    fontWeight: FontWeight.w900,
                    color: ink,
                  ),
                ),
              ),
              Text(
                '${score ~/ 20} / 5 correct · Saved to your profile',
                style: const TextStyle(color: ink, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        MusicPowerCard(power: Map<String, dynamic>.from(_result!['power'])),
        const SizedBox(height: 28),
        _label('YOUR LINER NOTES'),
        const SizedBox(height: 12),
        for (final r in _review)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  r['selected'] == r['correct']
                      ? Icons.check_circle_outline
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: ink,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    r['explanation'],
                    style: const TextStyle(height: 1.5, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        _button('Back to my artists', () => Navigator.pop(context)),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: () {
              Clipboard.setData(
                ClipboardData(
                  text:
                      'I scored $score/100 on ${_run!['artist']} in MATES Music Power. Can you beat it?',
                ),
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Challenge copied. Send it to a friend.'),
                ),
              );
            },
            child: const Text(
              'Copy my challenge',
              style: TextStyle(color: ink),
            ),
          ),
        ),
      ],
    );
  }
}
