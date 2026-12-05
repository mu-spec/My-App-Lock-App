import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/services/accessibility_lock_service.dart';
import 'package:smart_app_lock/services/impl/method_channel_accessibility_lock_service.dart';
import 'package:smart_app_lock/services/impl/static_accessibility_lock_service.dart';
import 'package:smart_app_lock/utilities/result.dart';

/// Phase 4C: the accessibility capability bridge — wire format on the
/// Dart side and the static test service.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('smart_app_lock/accessibility');
  const EventChannel eventsChannel =
      EventChannel('smart_app_lock/accessibility_events');
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockStreamHandler(eventsChannel, null);
  });

  group('MethodChannelAccessibilityLockService', () {
    test('isServiceEnabled decodes the native state', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        expect(call.method, 'isAccessibilityEnabled');
        return true;
      });
      final AccessibilityLockService service =
          MethodChannelAccessibilityLockService();
      final result = await service.isServiceEnabled();
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull, isTrue);
    });

    test('a null native result is treated as disabled', () async {
      messenger.setMockMethodCallHandler(
          channel, (MethodCall call) async => null);
      final AccessibilityLockService service =
          MethodChannelAccessibilityLockService();
      final result = await service.isServiceEnabled();
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull, isFalse);
    });

    test('requestServiceEnable reports the native intent result', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        expect(call.method, 'requestAccessibilityEnable');
        return true;
      });
      final AccessibilityLockService service =
          MethodChannelAccessibilityLockService();
      expect((await service.requestServiceEnable()).isSuccess, isTrue);

      messenger.setMockMethodCallHandler(
          channel, (MethodCall call) async => false);
      final result = await service.requestServiceEnable();
      expect(result.isFailure, isTrue);
      expect(result.errorOrNull.toString(),
          contains('Could not open the accessibility settings'));
    });

    test('platform errors fail closed', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        throw PlatformException(code: 'accessibility_error', message: 'boom');
      });
      final AccessibilityLockService service =
          MethodChannelAccessibilityLockService();
      expect((await service.isServiceEnabled()).isFailure, isTrue);
      expect((await service.requestServiceEnable()).isFailure, isTrue);
    });

    test('foregroundPackages relays native window-state events (Phase 5A)',
        () async {
      messenger.setMockStreamHandler(
        eventsChannel,
        MockStreamHandler.inline(
          onListen: (Object? arguments, MockStreamHandlerEventSink events) {
            events.success('com.example.chat');
            events.success('com.example.maps');
          },
        ),
      );
      final AccessibilityLockService service =
          MethodChannelAccessibilityLockService();
      final List<Result<String>> events = <Result<String>>[];
      final Completer<void> received = Completer<void>();
      final StreamSubscription<Result<String>> subscription =
          service.foregroundPackages.listen((Result<String> event) {
        events.add(event);
        if (events.length == 2 && !received.isCompleted) received.complete();
      });
      addTearDown(subscription.cancel);
      await received.future.timeout(const Duration(seconds: 5));

      expect(events, hasLength(2));
      expect(events[0].isSuccess, isTrue);
      expect(events[0].valueOrNull, 'com.example.chat');
      expect(events[1].valueOrNull, 'com.example.maps');
    });

    test(
        'foreground channel errors surface as failures (fail-quiet '
        'surface)', () async {
      messenger.setMockStreamHandler(
        eventsChannel,
        MockStreamHandler.inline(
          onListen: (Object? arguments, MockStreamHandlerEventSink events) {
            events.error(code: 'accessibility_error', message: 'boom');
          },
        ),
      );
      final AccessibilityLockService service =
          MethodChannelAccessibilityLockService();
      final List<Result<String>> events = <Result<String>>[];
      final Completer<void> received = Completer<void>();
      final StreamSubscription<Result<String>> subscription =
          service.foregroundPackages.listen((Result<String> event) {
        events.add(event);
        if (!received.isCompleted) received.complete();
      });
      addTearDown(subscription.cancel);
      await received.future.timeout(const Duration(seconds: 5));
      await pumpEventQueue();

      expect(events, hasLength(1));
      expect(events.single.isFailure, isTrue);
    });

    test('no native handler: the stream emits a failure, never data', () async {
      final AccessibilityLockService service =
          MethodChannelAccessibilityLockService();
      final List<Result<String>> events = <Result<String>>[];
      final Completer<void> received = Completer<void>();
      final StreamSubscription<Result<String>> subscription =
          service.foregroundPackages.listen((Result<String> event) {
        events.add(event);
        if (!received.isCompleted) received.complete();
      });
      addTearDown(subscription.cancel);
      // Await the actual asynchronous activation result, not an arbitrary
      // number of event-queue turns (which varies with system load).
      await received.future.timeout(const Duration(seconds: 5));
      await pumpEventQueue();

      expect(events, hasLength(1));
      expect(events.single.isFailure, isTrue);
      expect(events.single.errorOrNull, isA<MissingPluginException>());
    });

    test(
        'activation may finish after event-queue pumping; failure is delivered',
        () async {
      const MethodChannel activation =
          MethodChannel('smart_app_lock/accessibility_events');
      final Completer<void> started = Completer<void>();
      final Completer<void> release = Completer<void>();
      messenger.setMockMethodCallHandler(activation, (MethodCall call) async {
        if (call.method == 'listen') {
          started.complete();
          await release.future;
          throw MissingPluginException('delayed native handler');
        }
        return null;
      });
      addTearDown(() {
        if (!release.isCompleted) release.complete();
        messenger.setMockMethodCallHandler(activation, null);
      });
      final service = MethodChannelAccessibilityLockService();
      final List<Result<String>> events = <Result<String>>[];
      final Completer<void> received = Completer<void>();
      final subscription = service.foregroundPackages.listen((event) {
        events.add(event);
        if (!received.isCompleted) received.complete();
      });
      addTearDown(subscription.cancel);
      await started.future.timeout(const Duration(seconds: 5));
      await pumpEventQueue();
      expect(events, isEmpty,
          reason: 'queue pumping cannot complete a pending activation');
      release.complete();
      await received.future.timeout(const Duration(seconds: 5));
      expect(events, hasLength(1));
      expect(events.single.isFailure, isTrue);
      expect(events.single.errorOrNull, isA<MissingPluginException>());
    });
  });

  group('StaticAccessibilityLockService', () {
    test('mutable enabled state + request counter', () async {
      final StaticAccessibilityLockService service =
          StaticAccessibilityLockService(enabled: false);

      expect((await service.isServiceEnabled()).valueOrNull, isFalse);
      await service.requestServiceEnable();
      expect(service.requestServiceEnableCalls, 1);

      service.enabled = true; // simulated system-settings grant
      expect((await service.isServiceEnabled()).valueOrNull, isTrue);
    });
  });
}
