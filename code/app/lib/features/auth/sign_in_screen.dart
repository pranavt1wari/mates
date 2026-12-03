import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../widgets/page_shell.dart';
import 'auth_controller.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _controller = TextEditingController();
  bool _sending = false;
<<<<<<< HEAD
=======
  bool _phone = true;
>>>>>>> f0b5a70 (Mateswrap hosted demo)
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final identifier = _controller.text.trim();
    if (identifier.isEmpty) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
<<<<<<< HEAD
      final result = await ref.read(authControllerProvider.notifier).requestOtp(identifier);
      if (!mounted) return;
      context.push('/verify', extra: {'identifier': identifier, 'devCode': result.devCode});
=======
      final result = await ref
          .read(authControllerProvider.notifier)
          .requestOtp(identifier);
      if (!mounted) return;
      context.push(
        '/verify',
        extra: {'identifier': identifier, 'devCode': result.devCode},
      );
>>>>>>> f0b5a70 (Mateswrap hosted demo)
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: PageShell(
<<<<<<< HEAD
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(flex: 2),
              const _WaveMark(),
              const SizedBox(height: 28),
              Text.rich(
                TextSpan(
                  text: 'Find your people\non ',
                  style: text.displaySmall,
                  children: [
                    TextSpan(
                      text: 'Mates',
                      style: text.displaySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    TextSpan(text: '.', style: text.displaySmall),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'We match on what you actually listen to, watch and read — not on a bio.',
                style: text.bodyMedium?.copyWith(color: Palette.of(context).muted),
              ),
              const Spacer(flex: 2),
              TextField(
                controller: _controller,
                autocorrect: false,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(hintText: 'Email or phone number'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: text.bodyMedium?.copyWith(color: MateColors.danger),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _sending ? null : _submit,
                child: _sending
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Palette.of(context).ink),
                      )
                    : const Text('Send me a code'),
              ),
              const SizedBox(height: 18),
              Text(
                'We’ll text or email you a 6-digit code. No password to forget.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: Palette.of(context).muted),
              ),
              const Spacer(),
            ],
=======
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                const _WaveMark(),
                const SizedBox(height: 28),
                Text.rich(
                  TextSpan(
                    text: 'Find your people\non ',
                    style: text.displaySmall,
                    children: [
                      TextSpan(
                        text: 'Mates',
                        style: text.displaySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      TextSpan(text: '.', style: text.displaySmall),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'We match on what you actually listen to, watch and read — not on a bio.',
                  style: text.bodyMedium?.copyWith(
                    color: Palette.of(context).muted,
                  ),
                ),
                const SizedBox(height: 24),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      label: Text('Phone'),
                      icon: Icon(Icons.phone),
                    ),
                    ButtonSegment(
                      value: false,
                      label: Text('Email'),
                      icon: Icon(Icons.email_outlined),
                    ),
                  ],
                  selected: {_phone},
                  onSelectionChanged: _sending
                      ? null
                      : (v) => setState(() {
                          _phone = v.first;
                          _controller.clear();
                          _error = null;
                        }),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  autocorrect: false,
                  keyboardType: _phone
                      ? TextInputType.phone
                      : TextInputType.emailAddress,
                  autofillHints: [
                    _phone
                        ? AutofillHints.telephoneNumber
                        : AutofillHints.email,
                  ],
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: _phone
                        ? 'Phone number with country code'
                        : 'Email address',
                    hintText: _phone ? '+91 98765 43210' : 'you@example.com',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: text.bodyMedium?.copyWith(color: MateColors.danger),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _sending ? null : _submit,
                  child: _sending
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Palette.of(context).ink,
                          ),
                        )
                      : Text(
                          _phone ? 'Get free demo code' : 'Get email demo code',
                        ),
                ),
                const SizedBox(height: 16),
              ],
            ),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
          ),
        ),
      ),
    );
  }
}

/// Three offset arcs — the MATES mark. Drawn rather than shipped as an
/// asset so it scales and re-themes cleanly.
class _WaveMark extends StatelessWidget {
  const _WaveMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      width: 90,
      child: CustomPaint(painter: _WavePainter()),
    );
  }
}

class _WavePainter extends CustomPainter {
  static const _colors = [MateColors.music, MateColors.movie, MateColors.book];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _colors.length; i++) {
      final paint = Paint()
        ..color = _colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;

      final path = Path();
      final amplitude = size.height / 2 - 4;
      final phase = i * 0.7;
      for (var x = 0.0; x <= size.width; x += 1) {
<<<<<<< HEAD
        final y = size.height / 2 +
            amplitude * 0.8 * _sin((x / size.width) * 6.2831 + phase) * (1 - i * 0.22);
=======
        final y =
            size.height / 2 +
            amplitude *
                0.8 *
                _sin((x / size.width) * 6.2831 + phase) *
                (1 - i * 0.22);
>>>>>>> f0b5a70 (Mateswrap hosted demo)
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  static double _sin(double v) => math.sin(v);

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
