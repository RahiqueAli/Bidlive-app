import 'package:bidlive/presentation/screens/home/shell_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  for (final compact in [true, false]) {
    testWidgets('Floating navigation and sell action, compact: $compact',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(compact ? 320 : 1200, 680);
      addTearDown(tester.view.reset);
      final router = GoRouter(routes: [
        ShellRoute(
            builder: (_, __, child) => ShellScreen(child: child),
            routes: [
              for (final path in [
                '/',
                '/my-bids',
                '/notifications',
                '/profile'
              ])
                GoRoute(
                    path: path,
                    builder: (_, __) =>
                        Scaffold(body: Center(child: Text(path)))),
            ]),
        GoRoute(
            path: '/create-auction',
            builder: (_, __) => const Scaffold(body: Text('Create listing'))),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
        routerConfig: router,
        theme: compact ? ThemeData.dark() : ThemeData.light(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                disableAnimations: compact,
                padding: const EdgeInsets.only(bottom: 30),
                textScaler: TextScaler.linear(compact ? 1.5 : 1)),
            child: child!),
      ));
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byType(BackdropFilter));
      expect(bar.left, greaterThanOrEqualTo(12));
      expect(bar.width, lessThanOrEqualTo(548));
      expect(bar.bottom, lessThanOrEqualTo(650));
      for (final (label, path) in [
        ('Profile', '/profile'),
        ('My Bids', '/my-bids'),
        ('Alerts', '/notifications'),
        ('Home', '/')
      ]) {
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 130));
        await tester.pumpAndSettle();
        expect(find.text(path), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byTooltip('Sell an item'));
      await tester.pumpAndSettle();
      expect(find.text('Create listing'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('/'), findsOneWidget);
    });
  }
}
