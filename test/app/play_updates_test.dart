import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_documents/core/app/play_updates.dart';

import '../helpers/test_app.dart';

const _channel = MethodChannel('uz.freyzan.mdocumentsmanager/play_updates');

void main() {
  testWidgets('an unavailable Play update service leaves the app usable', (
    tester,
  ) async {
    await _pumpUpdates(tester, (call) async {
      throw PlatformException(code: 'unavailable');
    });

    expect(tester.takeException(), isNull);
    expect(find.text('Update ready to install'), findsNothing);
  });

  testWidgets('a completed download waits for the user to install it', (
    tester,
  ) async {
    var installs = 0;
    await _pumpUpdates(tester, (call) async {
      if (call.method == 'install') {
        installs++;
        return true;
      }
      return false;
    });

    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('downloaded'),
      ),
      null,
    );
    await tester.pumpAndSettle();

    expect(find.text('Update ready to install'), findsOneWidget);
    expect(installs, 0);

    await tester.tap(find.text('INSTALL'));
    await tester.pumpAndSettle();
    expect(installs, 1);
  });

  testWidgets('a failed installation can be retried by the user', (
    tester,
  ) async {
    var installs = 0;
    await _pumpUpdates(tester, (call) async {
      if (call.method == 'install') return ++installs > 1;
      return true;
    });

    await tester.tap(find.text('INSTALL'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't install the update"), findsOneWidget);
    expect(installs, 1);

    await tester.tap(find.text('RETRY'));
    await tester.pumpAndSettle();
    expect(installs, 2);
    expect(find.text("Couldn't install the update"), findsNothing);
  });

  testWidgets('resuming finds an update downloaded in the background', (
    tester,
  ) async {
    var downloaded = false;
    var checks = 0;
    await _pumpUpdates(tester, (call) async {
      if (call.method == 'check') checks++;
      return downloaded;
    });

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    downloaded = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(checks, 2);
    expect(find.text('Update ready to install'), findsOneWidget);
  });
}

Future<void> _pumpUpdates(
  WidgetTester tester,
  Future<Object?> Function(MethodCall) handler,
) async {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, handler);
  addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await pumpTestApp(tester, const PlayUpdates());
  await tester.pumpAndSettle();
}
