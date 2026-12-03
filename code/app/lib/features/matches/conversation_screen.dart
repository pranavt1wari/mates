import '../stories/plot_twist_screen.dart';

import 'package:go_router/go_router.dart';

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_exception.dart';
import '../auth/auth_controller.dart';
import '../activities/activities_screen.dart';

/// A shared room/direct conversation with bounded pages and retry-safe sends.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({
    super.key,
    required this.id,
    required this.room,
    this.title,
  });
  final String id;
  final bool room;
  final String? title;
  @override
  ConsumerState<ConversationScreen> createState() => _ConversationState();
}

class _ConversationState extends ConsumerState<ConversationScreen>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;
  Future<void> _draftWrite = Future<void>.value();
  List<Map<String, dynamic>> _messages = [];
  String? _cursor, _error, _sendId, _pendingText;
  String? _participantId, _participantName;
  bool _loading = true,
      _fetching = false,
      _sending = false,
      _active = true,
      _older = false;
  String get _base =>
      widget.room ? '/communities/${widget.id}' : '/matches/${widget.id}';
  String get _draftKey {
    final auth = ref.read(authControllerProvider).value;
    return 'draft:${auth is SignedIn ? auth.user.id : "signed-out"}:$_base';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restore();
    _load();
    if (!widget.room) _loadParticipant();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_active) _load(silent: true);
    });
  }

  Future<void> _loadParticipant() async {
    try {
      final person = await ref
          .read(authRepositoryProvider)
          .client
          .get('/matches/${widget.id}/participant');
      if (mounted) {
        setState(() {
          _participantId = person['id'] as String;
          _participantName = person['name'] as String?;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _openActivities() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ActivitiesScreen(id: widget.id, room: widget.room),
    ),
  );
  Future<void> _plotTwist() async {
    final opener = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => PlotTwistScreen(matchId: widget.id)),
    );
    if (mounted && opener != null) _chooseStarter(opener);
  }

  void _chooseStarter(String text) {
    _input.text = text;
    _saveDraft(text);
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted && _input.text.isEmpty) {
      _input.text = prefs.getString(_draftKey) ?? '';
    }
  }

  Future<void> _saveDraft(String text) {
    final key = _draftKey;
    return _draftWrite = _draftWrite.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, text);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) _load(silent: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false, bool older = false}) async {
    if (_fetching || (older && _cursor == null)) return;
    _fetching = true;
    if (older) setState(() => _older = true);
    try {
      final api = ref.read(authRepositoryProvider).client;
      final data = await api.getWithQuery('$_base/messages', {
        if (older) 'before': _cursor,
      });
      if (!mounted) return;
      final page = (data['messages'] as List).cast<Map<String, dynamic>>();
      final nearBottom = !_scroll.hasClients || _scroll.position.pixels < 100;
      setState(() {
        final gap =
            !older &&
            page.isNotEmpty &&
            _messages.isNotEmpty &&
            !page.any((p) => _messages.any((m) => m['id'] == p['id']));
        if (gap) _messages = [];
        final merged = {
          for (final m in _messages) m['id'] as String: m,
          for (final m in page) m['id'] as String: m,
        };
        _messages = merged.values.toList()
          ..sort((a, b) {
            final time = (b['sentAt'] as String).compareTo(
              a['sentAt'] as String,
            );
            return time != 0
                ? time
                : (b['id'] as String).compareTo(a['id'] as String);
          });
        if (older || _loading || gap) _cursor = data['nextCursor'] as String?;
        _loading = false;
        _error = null;
      });
      if (!older && nearBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
          if (e.statusCode == 403) _messages = [];
        });
      }
    } finally {
      _fetching = false;
      if (mounted) setState(() => _older = false);
    }
  }

  Future<void> _send() async {
    final content = _input.text.trim();
    if (content.isEmpty || _sending) return;
    if (_pendingText != content) {
      _sendId = List.generate(
        16,
        (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      _pendingText = content;
    }
    setState(() => _sending = true);
    try {
      final data = await ref
          .read(authRepositoryProvider)
          .client
          .post(
            '$_base/messages',
            body: {'content': content, 'clientId': _sendId},
          );
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((m) => m['id'] == data['id']);
        _messages.insert(0, data);
        _error = null;
      });
      if (_input.text.trim() == content) {
        _input.clear();
        await _saveDraft('');
      }
      _sendId = null;
      _pendingText = null;
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => _error = '${e.message} Your draft is saved. Tap send to retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _safety(String userId, String action) async {
    final input = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          action == 'block' ? 'Block this account?' : 'Report this account',
        ),
        content: action == 'block'
            ? const Text(
                'Direct interaction will stop and their room messages will be hidden.',
              )
            : TextField(
                controller: input,
                maxLength: 1000,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'What happened?'),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action == 'block' ? 'Block' : 'Submit report'),
          ),
        ],
      ),
    );
    final detail = input.text.trim();
    input.dispose();
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .client
          .post(
            '/users/$userId/$action',
            body: action == 'report'
                ? {'reason': 'conversation', 'detail': detail}
                : null,
          );
      if (!mounted) return;
      if (action == 'block') {
        setState(
          () => _messages.removeWhere(
            (m) => (m['senderId'] ?? (m['sender'] as Map?)?['id']) == userId,
          ),
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'block' ? 'Account blocked.' : 'Report submitted.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _participantName ??
              widget.title ??
              (widget.room ? 'Room conversation' : 'Conversation'),
        ),
        actions: [
          IconButton(
            tooltip: widget.room ? 'Room events' : 'Recommendation exchange',
            icon: Icon(widget.room ? Icons.event : Icons.playlist_add_check),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ActivitiesScreen(id: widget.id, room: widget.room),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: _openActivities,
                    icon: Icon(
                      widget.room ? Icons.event : Icons.playlist_add_check,
                    ),
                    label: Text(
                      widget.room ? 'Room events' : 'Recommendations',
                    ),
                  ),
                  if (!widget.room)
                    FilledButton.icon(
                      onPressed: _plotTwist,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('The Plot Twist'),
                    ),
                  if (!widget.room)
                    OutlinedButton.icon(
                      onPressed: () => _participantId == null
                          ? _loadParticipant()
                          : context.push('/compatibility/$_participantId'),
                      icon: const Icon(Icons.favorite_outline),
                      label: const Text('Why you matched'),
                    ),
                  if (_participantId != null)
                    PopupMenuButton<String>(
                      tooltip: 'Chat safety',
                      onSelected: (action) => _safety(_participantId!, action),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'block',
                          child: Text('Block account'),
                        ),
                        PopupMenuItem(
                          value: 'report',
                          child: Text('Report account'),
                        ),
                      ],
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('Safety'),
                      ),
                    ),
                ],
              ),
            ),
            if (_error != null)
              MaterialBanner(
                content: Text(_error!),
                actions: [
                  TextButton(
                    onPressed: () => _load(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _messages.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.room
                                    ? 'Start the room conversation'
                                    : 'You’re connected — say hello!',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Pick an opener to edit, or write your own message below.',
                              ),
                              const SizedBox(height: 12),
                              for (final starter in [
                                'What have you been listening to lately?',
                                'Want to trade a movie or book recommendation?',
                              ])
                                TextButton(
                                  onPressed: () => _chooseStarter(starter),
                                  child: Text(starter),
                                ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: _messages.length + (_cursor != null ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _messages.length) {
                          return TextButton(
                            onPressed: _older ? null : () => _load(older: true),
                            child: Text(
                              _older ? 'Loading…' : 'Load older messages',
                            ),
                          );
                        }
                        final m = _messages[index];
                        final mine = m['mine'] == true;
                        final sender = m['sender'] as Map?;
                        final at = DateTime.tryParse(m['sentAt'] as String)
                            ?.toLocal();
                        return Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 520),
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: mine
                                  ? colors.primaryContainer
                                  : colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (widget.room && !mine)
                                  Text(
                                    sender?['name'] as String? ?? 'Room member',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium,
                                  ),
                                if (!mine)
                                  PopupMenuButton<String>(
                                    tooltip: 'Conversation safety',
                                    onSelected: (action) => _safety(
                                      (m['senderId'] ?? sender?['id'])
                                          as String,
                                      action,
                                    ),
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'block',
                                        child: Text('Block account'),
                                      ),
                                      PopupMenuItem(
                                        value: 'report',
                                        child: Text('Report account'),
                                      ),
                                    ],
                                  ),
                                SelectableText(m['content'] as String),
                                if (at != null)
                                  Text(
                                    '${at.day}/${at.month} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      onChanged: _saveDraft,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 2000,
                      decoration: InputDecoration(
                        labelText: widget.room ? 'Message the room' : 'Message',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send message',
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
