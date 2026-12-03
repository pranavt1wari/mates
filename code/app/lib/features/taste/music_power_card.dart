import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';

final musicPowerProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(authRepositoryProvider).client.get('/me/music-power'),
);

class MusicPowerCard extends StatelessWidget {
  const MusicPowerCard({super.key, required this.power, this.onTap});
  final Map<String, dynamic> power;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff202620),
    borderRadius: BorderRadius.circular(28),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.bolt_rounded, color: Color(0xffd9f98a)),
                SizedBox(width: 8),
                Text(
                  'MUSIC POWER',
                  style: TextStyle(
                    color: Color(0xffd9f98a),
                    letterSpacing: 2,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              power['score'] == null
                  ? 'Know your records?'
                  : '${power['score']} / 100',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              power['score'] == null
                  ? 'Pick an artist. Prove your music knowledge.'
                  : '${power['artists']} artists tested · Best-round average',
              style: const TextStyle(color: Color(0xffd2d8cb), fontSize: 13),
            ),
            if ((power['best'] as List? ?? []).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final b in power['best'])
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .09),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${b['artist']} · ${b['score']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text(
              onTap != null
                  ? 'PLAY AN ARTIST ROUND  ↗'
                  : 'Earned in MATES music quizzes',
              style: const TextStyle(
                color: Color(0xffd9f98a),
                fontSize: 11,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
