import 'package:flutter/material.dart';

const storyLime = Color(0xFFD5FF5F);
const storyPink = Color(0xFFFF8FBD);
const storyInk = Color(0xFF17131F);

class StoryPanel extends StatelessWidget {
  const StoryPanel({super.key, required this.child, this.color = storyInk});
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(28),
    ),
    child: DefaultTextStyle(
      style: TextStyle(
        color: color == storyInk ? Colors.white : storyInk,
        fontSize: 15,
        fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
        height: 1.4,
      ),
      child: child,
    ),
  );
}

class StoryHero extends StatelessWidget {
  const StoryHero({super.key, required this.story});
  final Map<String, dynamic> story;
  @override
  Widget build(BuildContext context) {
    final vibe = story['vibe'] as Map;
    final counts = story['counts'] as Map;
    return StoryPanel(
      color: storyLime,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MATES / TASTE WRAPPED',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              color: storyInk,
            ),
          ),
          const SizedBox(height: 36),
          Text(
            story['personality'] as String,
            style: const TextStyle(
              fontSize: 37,
              height: 1.06,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.5,
              color: storyInk,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: storyInk,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              vibe['title'] as String,
              style: const TextStyle(
                color: storyLime,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(vibe['line'] as String),
          const SizedBox(height: 28),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              for (final entry in {
                'music': 'MUSIC',
                'movie': 'FILMS',
                'book': 'BOOKS',
              }.entries)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${counts[entry.key]}',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: storyInk,
                      ),
                    ),
                    Text(
                      entry.value,
                      style: const TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.5,
                        color: storyInk,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'A snapshot of saved favourites.\nNo streaming history. Just your lore.',
            style: TextStyle(fontSize: 11, color: storyInk),
          ),
        ],
      ),
    );
  }
}
