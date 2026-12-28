import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forever_padel/core/services/api_client.dart';
import 'package:forever_padel/main.dart';

void main() {
  testWidgets('home hero and quick actions fit compact mobile widths', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final layoutErrors = <String>[];
    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      layoutErrors.add(details.toString());
    };

    try {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      await tester.pumpWidget(ForeverPadelApp(auth: AuthState()));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(360, 800));
      await tester.pump();
    } finally {
      FlutterError.onError = previousErrorHandler;
    }

    expect(
      layoutErrors.where((error) => error.contains('RenderFlex overflowed')),
      isEmpty,
      reason: layoutErrors.join('\n'),
    );
  });

  testWidgets(
    'app screens render without RenderFlex overflow on iPad and desktop sizes',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final layoutErrors = <String>[];
      final previousErrorHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        layoutErrors.add(details.exceptionAsString());
      };

      const viewports = <Size>[
        Size(390, 844), // iPhone
        Size(768, 1024), // iPad Portrait
        Size(834, 1194), // iPad Air Portrait
        Size(1024, 768), // iPad Landscape
        Size(1024, 1366), // iPad Pro Portrait
        Size(1280, 900), // Desktop
      ];

      try {
        await tester.pumpWidget(ForeverPadelApp(auth: AuthState()));
        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          await tester.pump();
        }
      } finally {
        FlutterError.onError = previousErrorHandler;
      }

      expect(
        layoutErrors.where((error) => error.contains('RenderFlex overflowed')),
        isEmpty,
        reason: layoutErrors.join('\n'),
      );
    },
  );
}
