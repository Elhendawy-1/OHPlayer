import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/player/skip/custom_skip_controller.dart';

void main() {
  test('applies independent rewind and forward seconds', () {
    final controller = CustomSkipController(stackWindowMs: 900);
    final back = controller.computeSkip(
      direction: SkipDirection.backward,
      currentPositionMs: 45000,
      durationMs: 120000,
      backwardSeconds: 10,
      forwardSeconds: 30,
      nowMs: 1000,
    );
    expect(back.totalDeltaSeconds, 10);
    expect(back.targetPositionMs, 35000);

    final fwd = controller.computeSkip(
      direction: SkipDirection.forward,
      currentPositionMs: 35000,
      durationMs: 120000,
      backwardSeconds: 10,
      forwardSeconds: 30,
      nowMs: 1200,
    );
    expect(fwd.totalDeltaSeconds, 30);
    expect(fwd.tapCount, 1);
    expect(fwd.targetPositionMs, 65000);
  });

  test('stacks consecutive taps within window and resets after timeout', () {
    final controller = CustomSkipController(stackWindowMs: 900);
    final t1 = controller.computeSkip(
      direction: SkipDirection.forward,
      currentPositionMs: 10000,
      durationMs: 200000,
      backwardSeconds: 10,
      forwardSeconds: 30,
      nowMs: 1000,
    );
    final t2 = controller.computeSkip(
      direction: SkipDirection.forward,
      currentPositionMs: t1.targetPositionMs,
      durationMs: 200000,
      backwardSeconds: 10,
      forwardSeconds: 30,
      nowMs: 1400,
    );
    final t3 = controller.computeSkip(
      direction: SkipDirection.forward,
      currentPositionMs: t2.targetPositionMs,
      durationMs: 200000,
      backwardSeconds: 10,
      forwardSeconds: 30,
      nowMs: 1900,
    );

    expect(t1.totalDeltaSeconds, 30);
    expect(t2.totalDeltaSeconds, 60);
    expect(t3.totalDeltaSeconds, 90);
    expect(t3.tapCount, 3);
    expect(t3.targetPositionMs, 100000);

    final afterTimeout = controller.computeSkip(
      direction: SkipDirection.forward,
      currentPositionMs: 100000,
      durationMs: 200000,
      backwardSeconds: 10,
      forwardSeconds: 30,
      nowMs: 3500,
    );
    expect(afterTimeout.totalDeltaSeconds, 30);
    expect(afterTimeout.tapCount, 1);
  });

  test('clamps skip targets cleanly to video boundaries', () {
    final controller = CustomSkipController();
    final startClamp = controller.computeSkip(
      direction: SkipDirection.backward,
      currentPositionMs: 3000,
      durationMs: 60000,
      backwardSeconds: 10,
      forwardSeconds: 30,
      nowMs: 1000,
    );
    expect(startClamp.targetPositionMs, 0);

    final endClamp = controller.computeSkip(
      direction: SkipDirection.forward,
      currentPositionMs: 50000,
      durationMs: 60000,
      backwardSeconds: 10,
      forwardSeconds: 30,
      nowMs: 2500,
    );
    expect(endClamp.targetPositionMs, 60000);
  });

  test('triggers smart rewind only after long pause when enabled', () {
    final controller = CustomSkipController(
      smartRewindPauseThresholdMs: 30000,
      smartRewindAmountMs: 2000,
    );
    expect(
      controller.computeSmartRewindTarget(
        currentPositionMs: 20000,
        pausedDurationMs: 10000,
        enabled: true,
      ),
      isNull,
    );
    expect(
      controller.computeSmartRewindTarget(
        currentPositionMs: 20000,
        pausedDurationMs: 45000,
        enabled: false,
      ),
      isNull,
    );
    expect(
      controller.computeSmartRewindTarget(
        currentPositionMs: 20000,
        pausedDurationMs: 45000,
        enabled: true,
      ),
      18000,
    );
    expect(
      controller.computeSmartRewindTarget(
        currentPositionMs: 1000,
        pausedDurationMs: 45000,
        enabled: true,
      ),
      0,
    );
  });
}
