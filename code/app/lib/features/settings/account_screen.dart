import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../auth/auth_controller.dart';

import 'package:image_picker/image_picker.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});
  @override
  ConsumerState<AccountScreen> createState() => _AccountState();
}

class _AccountState extends ConsumerState<AccountScreen> {
  final _pinned = TextEditingController(),
      _currently = TextEditingController(),
      _prompt = TextEditingController();
  Map<String, dynamic> _privacy = {
        'music': 'full',
        'movie': 'full',
        'book': 'full',
      },
      _recap = {};
  List<Map<String, dynamic>> _blocks = [];
  bool _notifications = true, _paused = false, _loading = true, _saving = false;
  String? _error;
  Uint8List? _photoBytes;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pinned.dispose();
    _currently.dispose();
    _prompt.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final api = ref.read(authRepositoryProvider).client;
      final p = await api.get('/me/preferences'),
          v = await api.get('/me/privacy'),
          b = await api.get('/me/blocks'),
          r = await api.get('/me/recap');
      if (!mounted) return;
      final d = p['details'] as Map? ?? {};
      setState(() {
        _paused = p['paused'] == true;
        _notifications = p['notifications'] != false;
        _pinned.text = d['pinned'] as String? ?? '';
        _currently.text = d['currently'] as String? ?? '';
        _prompt.text = d['prompt'] as String? ?? '';
        _privacy = v;
        _blocks = (b['users'] as List).cast<Map<String, dynamic>>();
        _recap = r;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _loading = false;
        });
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
      if (mounted) setState(() => _error = null);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() => _run(() async {
    final api = ref.read(authRepositoryProvider).client;
    await api.patch(
      '/me/preferences',
      body: {
        'paused': _paused,
        'notifications': _notifications,
        'details': {
          'pinned': _pinned.text,
          'currently': _currently.text,
          'prompt': _prompt.text,
        },
      },
    );
    await api.patch('/me/privacy', body: _privacy);
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile and privacy saved.')),
      );
  });
  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1200,
    );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 3_000_000) {
      setState(() => _error = 'Choose a photo under 3 MB.');
      return;
    }
    await _run(() async {
      final ext = file.name.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
      await ref
          .read(authRepositoryProvider)
          .client
          .patch(
            '/me',
            body: {'photoUrl': 'data:image/$ext;base64,${base64Encode(bytes)}'},
          );
      setState(() => _photoBytes = bytes);
      await ref.read(authControllerProvider.notifier).refreshUser();
    });
  }

  Future<void> _export() => _run(() async {
    final data = await ref
        .read(authRepositoryProvider)
        .client
        .get('/me/export');
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your account export'),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: SelectableText(
              const JsonEncoder.withIndent('  ').convert(data),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  });
  Future<void> _delete() async {
    final input = TextEditingController();
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Your profile, messages, recommendations and memberships will be removed. This cannot be undone. Type DELETE to confirm.',
            ),
            TextField(controller: input),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, input.text == 'DELETE'),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    input.dispose();
    if (yes != true || !mounted) return;
    await _run(() async {
      await ref.read(authRepositoryProvider).client.deleteAccount();
      await ref.read(authControllerProvider.notifier).signOut();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile & privacy')),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _saving ? null : _pickPhoto,
                      child: CircleAvatar(
                        radius: 52,
                        backgroundImage: _photoBytes != null
                            ? MemoryImage(_photoBytes!)
                            : null,
                        child: _photoBytes == null
                            ? const Icon(Icons.add_a_photo_outlined, size: 30)
                            : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Add a profile photo',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Text(
                      'A clear face photo helps people recognise you.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              Text('This week', style: Theme.of(context).textTheme.titleLarge),
              Text(
                '${_recap['connections'] ?? 0} new connections • ${_recap['messages'] ?? 0} messages • ${_recap['recommendations'] ?? 0} recommendations',
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _pinned,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Pinned favourites',
                  helperText: 'The music, films and books you want people to know you for.',
                ),
              ),
              TextField(
                controller: _currently,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Currently listening / watching / reading',
                ),
              ),
              TextField(
                controller: _prompt,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'A favourite I will always defend — and why',
                ),
              ),
              SwitchListTile(
                value: _paused,
                onChanged: (v) => setState(() => _paused = v),
                title: const Text('Pause discovery'),
                subtitle: const Text(
                  'Keep your conversations while taking a break from new introductions.',
                ),
              ),
              SwitchListTile(
                value: _notifications,
                onChanged: (v) => setState(() => _notifications = v),
                title: const Text('In-app notifications'),
              ),
              const Text(
                'Taste visibility',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text(
                'Full shares favourites. Aggregate shares broad genres and eras. Hidden removes this domain from public comparisons.',
              ),
              for (final domain in ['music', 'movie', 'book'])
                ListTile(
                  title: Text(domain),
                  trailing: DropdownButton<String>(
                    value: _privacy[domain] as String? ?? 'full',
                    items: [
                      for (final v in ['full', 'aggregate', 'hidden'])
                        DropdownMenuItem(value: v, child: Text(v)),
                    ],
                    onChanged: (v) => setState(() => _privacy[domain] = v),
                  ),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save profile & privacy'),
              ),
              const SizedBox(height: 24),
              const Text(
                'Blocked accounts',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              if (_blocks.isEmpty) const Text('No blocked accounts.'),
              for (final b in _blocks)
                ListTile(
                  title: Text(b['name'] as String? ?? 'Account'),
                  trailing: TextButton(
                    onPressed: _saving
                        ? null
                        : () => _run(() async {
                            await ref
                                .read(authRepositoryProvider)
                                .client
                                .delete('/me/blocks/${b['id']}');
                            await _load();
                          }),
                    child: const Text('Unblock'),
                  ),
                ),
              ListTile(
                title: const Text('Sign out all sessions'),
                leading: const Icon(Icons.logout),
                onTap: _saving
                    ? null
                    : () => _run(() async {
                        await ref
                            .read(authRepositoryProvider)
                            .client
                            .post('/me/sessions/revoke');
                        await ref
                            .read(authControllerProvider.notifier)
                            .signOut();
                      }),
              ),
              ListTile(
                title: const Text('Export my data'),
                leading: const Icon(Icons.download),
                onTap: _saving ? null : _export,
              ),
              ListTile(
                title: const Text('Delete account'),
                leading: const Icon(Icons.delete_outline),
                onTap: _saving ? null : _delete,
              ),
            ],
          ),
  );
}
