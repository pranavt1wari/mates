import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../widgets/entrance.dart';
import '../../widgets/page_shell.dart';
import '../auth/auth_controller.dart';
import '../discovery/discovery_controller.dart';
import '../graph/graph_controller.dart';
import '../taste/taste_controller.dart';
import '../taste/taste_models.dart';

/// Second onboarding step: pick taste before entering the app.
///
/// This exists because compatibility needs BOTH sides to have taste — a user
/// who reaches Discover empty sees 0% against everyone, which reads as broken.
/// Picks are tap-to-select from what the pool already likes, so the very first
/// Discover screen has real overlap in it.
class TasteStepScreen extends ConsumerStatefulWidget {
  const TasteStepScreen({super.key});

  @override
  ConsumerState<TasteStepScreen> createState() => _TasteStepScreenState();
}

class _TasteStepScreenState extends ConsumerState<TasteStepScreen> {
  final _selected = <TasteDomain, List<TasteItem>>{
    TasteDomain.music: [],
    TasteDomain.movie: [],
    TasteDomain.book: [],
  };
  final _starters = <TasteDomain, List<TasteItem>>{};

  TasteDomain _domain = TasteDomain.music;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String _progress = '';
<<<<<<< HEAD
=======
  final _searchController = TextEditingController();
  List<TasteItem> _searchResults = const [];
  bool _searching = false;
>>>>>>> f0b5a70 (Mateswrap hosted demo)

  static const _minimum = 3;

  @override
  void initState() {
    super.initState();
    _load();
  }

<<<<<<< HEAD
=======
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search(String value) async {
    final query = value.trim();
    if (query.length < 2) {
      if (mounted) setState(() => _searchResults = const []);
      return;
    }
    setState(() => _searching = true);
    try {
      final result = await ref.read(tasteRepositoryProvider).search(_domain, query);
      if (mounted && _searchController.text.trim() == query) setState(() => _searchResults = result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _chooseSearchResult(TasteItem item) {
    setState(() {
      final list = _selected[_domain]!;
      if (!list.any((value) => value.key == item.key)) list.add(item);
      if (!(_starters[_domain] ?? const <TasteItem>[]).any((value) => value.key == item.key)) {
        _starters[_domain] = [item, ...(_starters[_domain] ?? const <TasteItem>[])];
      }
      _searchController.clear();
      _searchResults = const [];
    });
  }

>>>>>>> f0b5a70 (Mateswrap hosted demo)
  Future<void> _load() async {
    try {
      final repo = ref.read(tasteRepositoryProvider);
      for (final domain in TasteDomain.values) {
        _starters[domain] = await repo.starters(domain);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

<<<<<<< HEAD
=======
  Future<void> _addOwn() async {
    final input=TextEditingController();
    final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text('Add a ${_domain.label} favourite'),content:TextField(controller:input,maxLength:160,autofocus:true,decoration:const InputDecoration(labelText:'Title or artist')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,input.text.trim()),child:const Text('Add'))]));
    input.dispose();if(value==null||value.isEmpty||!mounted)return;
    final item=TasteItem.fromJson({'key':'manual:${_domain.id}:${Uri.encodeComponent(value.trim().toLowerCase().replaceAll(RegExp(r'\s+'),' '))}','label':value});
    setState((){(_starters[_domain]??=[]).removeWhere((v)=>v.key==item.key);_starters[_domain]!.insert(0,item);if(!_selected[_domain]!.any((v)=>v.key==item.key))_selected[_domain]!.add(item);});
  }

>>>>>>> f0b5a70 (Mateswrap hosted demo)
  int get _total => _selected.values.fold(0, (a, b) => a + b.length);

  void _toggle(TasteItem item) {
    setState(() {
      final list = _selected[_domain]!;
      final existing = list.indexWhere((i) => i.key == item.key);
      existing >= 0 ? list.removeAt(existing) : list.add(item);
    });
  }

  Future<void> _finish() async {
    if (_total < _minimum) {
      setState(() => _error = 'Pick at least $_minimum things so we can find your people.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _progress = 'Saving your taste…';
    });

    try {
<<<<<<< HEAD
      final repo = ref.read(tasteRepositoryProvider);
      for (final entry in _selected.entries) {
        for (final item in entry.value) {
          await repo.add(entry.key, item);
        }
      }

      // Build a pool shaped by what was just picked, so Discover opens with
      // real matches rather than an empty queue of strangers at 0%.
      setState(() => _progress = 'Finding people on your wavelength…');
      await ref.read(authRepositoryProvider).client.post('/me/bootstrap');
=======
      await ref.read(authRepositoryProvider).client.post('/me/taste/import', body: {
        'items': [for(final entry in _selected.entries) for(final item in entry.value) {'domain':entry.key.id,...item.toJson()}],
      });

      setState(() => _progress = 'Preparing your profile…');
>>>>>>> f0b5a70 (Mateswrap hosted demo)

      await ref.read(authRepositoryProvider).client.patch('/me', body: {
        'onboardingStage': 'complete',
      });

      ref.invalidate(tasteControllerProvider);
      ref.invalidate(discoveryControllerProvider);
      ref.invalidate(matchesControllerProvider);
      ref.invalidate(requestsControllerProvider);
      ref.invalidate(communitiesControllerProvider);
      ref.invalidate(dropsControllerProvider);

      await ref.read(authControllerProvider.notifier).refreshUser();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final items = _starters[_domain] ?? const <TasteItem>[];
    final chosen = _selected[_domain]!;

    if (_saving) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                  height: 26, width: 26, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(height: 20),
              Text(_progress, style: text.bodyMedium?.copyWith(color: palette.muted)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: PageShell(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 26),
              Text('What are you into?', style: text.displaySmall),
              const SizedBox(height: 10),
              Text(
                'Tap anything you love. This is what we match on — pick at least $_minimum.',
                style: text.bodyMedium?.copyWith(color: palette.muted),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  for (final domain in TasteDomain.values)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: _DomainTab(
                          domain: domain,
                          count: _selected[domain]!.length,
                          selected: _domain == domain,
                          onTap: () => setState(() => _domain = domain),
                        ),
                      ),
                    ),
                ],
              ),
<<<<<<< HEAD
              const SizedBox(height: 16),
=======
              TextButton.icon(onPressed: _addOwn, icon: const Icon(Icons.add), label: const Text('Add your own favourite')),
              TextField(
                controller: _searchController,
                onChanged: _search,
                decoration: InputDecoration(
                  labelText: 'Search ${_domain.label.toLowerCase()}',
                  hintText: _domain == TasteDomain.music ? 'Search any artist' : 'Search any title',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searching ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
                ),
              ),
              if (_searchResults.isNotEmpty)
                Container(
                  constraints: const BoxConstraints(maxHeight: 220),
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(color: palette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: palette.stroke)),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _searchResults.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: palette.stroke),
                    itemBuilder: (_, index) {
                      final item = _searchResults[index];
                      return ListTile(dense: true, leading: Icon(_domain.icon, color: palette.domain(_domain.id)), title: Text(item.label), subtitle: item.subtitle == null ? null : Text(item.subtitle!), trailing: const Icon(Icons.add_rounded), onTap: () => _chooseSearchResult(item));
                    },
                  ),
                ),
              const SizedBox(height: 8),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
              Expanded(
                child: _loading
                    ? const Center(
                        child: SizedBox(
                            height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2)))
                    : items.isEmpty
                        ? Center(
                            child: Text('Nothing to show yet.',
                                style: text.bodySmall?.copyWith(color: palette.muted)))
                        : SingleChildScrollView(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (var i = 0; i < items.length; i++)
                                  Entrance(
                                    delay: Duration(milliseconds: (i.clamp(0, 12)) * 28),
                                    offset: 8,
                                    child: _TasteChip(
                                      item: items[i],
                                      domain: _domain,
                                      selected: chosen.any((c) => c.key == items[i].key),
                                      onTap: () => _toggle(items[i]),
                                    ),
                                  ),
                              ],
                            ),
                          ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: text.bodySmall?.copyWith(color: MateColors.danger)),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _finish,
                child: Text(_total == 0 ? 'Pick a few to continue' : 'Continue with $_total'),
              ),
              const SizedBox(height: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _DomainTab extends StatelessWidget {
  const _DomainTab({
    required this.domain,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final TasteDomain domain;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final accent = palette.domain(domain.id);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.15) : palette.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: selected ? accent : palette.stroke),
        ),
        child: Column(
          children: [
            Icon(domain.icon, size: 17, color: selected ? accent : palette.muted),
            const SizedBox(height: 5),
            Text(
              count == 0 ? domain.label : '${domain.label} · $count',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? accent : palette.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TasteChip extends StatelessWidget {
  const _TasteChip({
    required this.item,
    required this.domain,
    required this.selected,
    required this.onTap,
  });

  final TasteItem item;
  final TasteDomain domain;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final accent = palette.domain(domain.id);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : palette.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? accent : palette.stroke),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              Icon(Icons.check_rounded, size: 15, color: accent),
              const SizedBox(width: 6),
            ],
            Text(
              item.label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? accent : palette.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
