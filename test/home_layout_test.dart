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
      layoutErrors.add(details.exceptionAsString());
    };
    addTearDown(() => FlutterError.onError = previousErrorHandler);

    await tester.binding.setSurfaceSize(const Size(320, 800));
    await tester.pumpWidget(ForeverPadelApp(auth: AuthState()));
    await tester.pump();
    expect(
      layoutErrors.where(
        (error) =>
            error.contains('RenderFlex overflowed') && error.contains('bottom'),
      ),
      isEmpty,
      reason: layoutErrors.join('\n'),
    );

    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pump();
    expect(
      layoutErrors.where(
        (error) =>
            error.contains('RenderFlex overflowed') && error.contains('bottom'),
      ),
      isEmpty,
      reason: layoutErrors.join('\n'),
    );
  });
}
