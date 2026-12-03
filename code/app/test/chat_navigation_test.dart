import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mates_app/features/discovery/discovery_models.dart';
import 'package:mates_app/features/graph/graph_controller.dart';
import 'package:mates_app/features/graph/graph_models.dart';
import 'package:mates_app/features/graph/requests_screen.dart';

class AcceptingRequests extends RequestsController {
  @override
  Future<List<ConnectionRequest>> build() async => const [
    ConnectionRequest(id: 'request', user: PublicUser(id: 'person', name: 'Ada'), overallScore: 85),
  ];

  @override
  Future<void> refresh() async {}

  @override
  Future<String> accept(ConnectionRequest request) async {
    // Reproduce the request card disappearing as soon as acceptance succeeds.
    state = const AsyncData([]);
    await Future<void>.delayed(Duration.zero);
    return 'accepted-match';
  }
}

void main() {
  testWidgets('accept opens the conversation even when its request card disappears', (tester) async {
    final router = GoRouter(initialLocation: '/requests', routes: [
      GoRoute(path: '/requests', builder: (_, _) => const RequestsScreen()),
      GoRoute(path: '/chat/:id', builder: (_, state) => Scaffold(body: Text('Chat ${state.pathParameters['id']}'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [requestsControllerProvider.overrideWith(AcceptingRequests.new)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.text('Chat accepted-match'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
