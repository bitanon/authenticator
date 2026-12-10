import 'package:authenticator/features/accounts/application/time_sync.dart';
import 'package:authenticator/features/accounts/domain/code_time.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

void main() {
  late FakeClock clock;
  late int systemCalls;
  late int remoteCalls;
  Duration? systemAnswer;
  Duration? remoteAnswer;
  late TimeSync sync;

  setUp(() {
    clock = FakeClock();
    systemCalls = 0;
    remoteCalls = 0;
    systemAnswer = null;
    remoteAnswer = null;
    sync = TimeSync(
      system: () async {
        systemCalls++;
        return systemAnswer;
      },
      remote: () async {
        remoteCalls++;
        return remoteAnswer;
      },
      now: clock.now,
    );
  });

  tearDown(CodeTime.reset);

  test('uses the system time and asks no server', () async {
    systemAnswer = const Duration(minutes: 3);
    remoteAnswer = const Duration(minutes: 9);
    await sync.refresh();
    expect(CodeTime.offset, const Duration(minutes: 3));
    expect(remoteCalls, 0);
  });

  test('asks the server only when the system has no time', () async {
    remoteAnswer = const Duration(seconds: -45);
    await sync.refresh();
    expect(systemCalls, 1);
    expect(remoteCalls, 1);
    expect(CodeTime.offset, const Duration(seconds: -45));
  });

  test('asks the server at most once an hour', () async {
    remoteAnswer = const Duration(seconds: 40);
    await sync.refresh();
    clock.advance(const Duration(minutes: 30));
    await sync.refresh();
    expect(systemCalls, 2);
    expect(remoteCalls, 1);
    clock.advance(const Duration(minutes: 31));
    await sync.refresh();
    expect(remoteCalls, 2);
  });

  test('checks at most once a minute', () async {
    systemAnswer = const Duration(seconds: 30);
    await sync.refresh();
    await sync.refresh();
    expect(systemCalls, 1);
    clock.advance(const Duration(minutes: 1));
    await sync.refresh();
    expect(systemCalls, 2);
  });

  test('keeps the last offset when nothing answers', () async {
    systemAnswer = const Duration(minutes: 2);
    await sync.refresh();
    final measured = clock.now();
    systemAnswer = null;
    clock.advance(const Duration(minutes: 5));
    await sync.refresh();
    expect(CodeTime.offset, const Duration(minutes: 2));
    expect(CodeTime.measuredAt, measured);
  });

  test('records when it last measured', () async {
    expect(CodeTime.measuredAt, isNull);
    await sync.refresh();
    expect(CodeTime.measuredAt, isNull);
    clock.advance(const Duration(hours: 1));
    systemAnswer = Duration.zero;
    await sync.refresh();
    expect(CodeTime.measuredAt, clock.now());
  });
}
