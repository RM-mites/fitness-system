import 'package:fitness_system/features/workouts/widgets/rest_timer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('auto-starts and counts down from its configured duration', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: RestTimer(initialSeconds: 35, autoStart: true)),
      ),
    );
    await tester.pump();

    expect(find.text('0:35'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('0:34'), findsOneWidget);
  });

  testWidgets('quick adjustments work while preventing negative time', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RestTimer(initialSeconds: 30))),
    );

    await tester.tap(find.text('+15s'));
    await tester.pump();
    expect(find.text('0:45'), findsOneWidget);

    await tester.tap(find.text('-15s'));
    await tester.pump();
    expect(find.text('0:30'), findsOneWidget);

    await tester.tap(find.text('-15s'));
    await tester.pump();
    await tester.tap(find.text('-15s'));
    await tester.pump();
    expect(find.text('0:00'), findsOneWidget);
  });

  testWidgets('manual start and pause retain a single countdown', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RestTimer(initialSeconds: 20))),
    );

    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('0:19'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('0:19'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('0:18'), findsOneWidget);
  });
}
