import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lg_remote_pro/protocol/air_mouse_math.dart';

void main() {
  group('AirMouseFilter', () {
    test('deadzone suppresses small jitter', () {
      final filter = AirMouseFilter()..updateGravity(0, 9.8, 0);
      expect(
        filter.processGyro(
          gx: 0.03,
          gy: -0.03,
          gz: 0.02,
          dtSeconds: 0.02,
          sensitivity: 1.0,
        ),
        isNull,
      );
    });

    test('rightward wrist yaw yields positive dx across flat, upright, and 45° tilt', () {
      final flat = AirMouseFilter()..updateGravity(0, 0, 9.8);
      final flatDelta = flat.processGyro(
        gx: 0,
        gy: 0,
        gz: -1.5,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      );
      expect(flatDelta, isNotNull);
      expect(flatDelta!.dx, greaterThan(0));

      final upright = AirMouseFilter()..updateGravity(0, 9.8, 0);
      final uprightDelta = upright.processGyro(
        gx: 0,
        gy: -1.5,
        gz: 0,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      );
      expect(uprightDelta, isNotNull);
      expect(uprightDelta!.dx, greaterThan(0));

      final c = 9.8 / math.sqrt(2);
      final tilted = AirMouseFilter()..updateGravity(0, c, c);
      final tiltedDelta = tilted.processGyro(
        gx: 0,
        gy: -1.1,
        gz: -1.1,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      );
      expect(tiltedDelta, isNotNull);
      expect(tiltedDelta!.dx, greaterThan(0));
    });

    test('equal yaw and pitch rates boost horizontal dx ~2x over vertical dy', () {
      final yawFilter = AirMouseFilter()..updateGravity(0, 0, 9.8);
      final pitchFilter = AirMouseFilter()..updateGravity(0, 0, 9.8);
      final dx = yawFilter.processGyro(
        gx: 0,
        gy: 0,
        gz: -0.5,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      )!;
      final dy = pitchFilter.processGyro(
        gx: 0.5,
        gy: 0,
        gz: 0,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      )!;
      expect(dx.dx.abs(), greaterThanOrEqualTo(dy.dy.abs() * 1.7));
    });

    test('45° tilt in-plane sweep avoids attenuation and wrist-roll cancellation', () {
      final flat = AirMouseFilter()..updateGravity(0, 0, 9.8);
      final flatDelta = flat.processGyro(
        gx: 0,
        gy: 0,
        gz: -1.5,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      )!;

      final c = 9.8 / math.sqrt(2);
      final tilted = AirMouseFilter()..updateGravity(0, c, c);
      final tiltedPure = tilted.processGyro(
        gx: 0,
        gy: 0,
        gz: -1.5,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      )!;
      expect(tiltedPure.dx, flatDelta.dx);

      final tiltedRoll = AirMouseFilter()..updateGravity(0, c, c);
      final rollDelta = tiltedRoll.processGyro(
        gx: 0,
        gy: 0.5,
        gz: -1.5,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      )!;
      expect(rollDelta.dx, flatDelta.dx);
    });

    test('pitching top of phone up (+gx) yields negative dy', () {
      final filter = AirMouseFilter()..updateGravity(0, 9.8, 0);
      final delta = filter.processGyro(
        gx: 1.5,
        gy: 0,
        gz: 0,
        dtSeconds: 0.02,
        sensitivity: 1.0,
      );
      expect(delta, isNotNull);
      expect(delta!.dy, lessThan(0));
    });

    test('sensitivity scales output, fast sweeps accelerate, and deltas clamp to [-120, 120]', () {
      final low = AirMouseFilter()..updateGravity(0, 9.8, 0);
      final high = AirMouseFilter()..updateGravity(0, 9.8, 0);
      final dLow = low.processGyro(
        gx: 0,
        gy: -1.0,
        gz: 0,
        dtSeconds: 0.02,
        sensitivity: 0.5,
      )!;
      final dHigh = high.processGyro(
        gx: 0,
        gy: -1.0,
        gz: 0,
        dtSeconds: 0.02,
        sensitivity: 2.0,
      )!;
      expect(dHigh.dx, greaterThan(dLow.dx));

      final slow = AirMouseFilter()..updateGravity(0, 0, 9.8);
      final fast = AirMouseFilter()..updateGravity(0, 0, 9.8);
      final dSlow = slow.processGyro(gx: 0, gy: 0, gz: -0.5, dtSeconds: 0.02, sensitivity: 1.0)!;
      final dFast = fast.processGyro(gx: 0, gy: 0, gz: -2.0, dtSeconds: 0.02, sensitivity: 1.0)!;
      // 4x angular velocity should yield > 4x movement thanks to gentle acceleration
      expect(dFast.dx / dSlow.dx, greaterThan(4.0));

      final extreme = AirMouseFilter()..updateGravity(0, 9.8, 0);
      final clamped = extreme.processGyro(
        gx: 20.0,
        gy: -20.0,
        gz: 0,
        dtSeconds: 0.1,
        sensitivity: 3.0,
      )!;
      expect(clamped.dx, 120);
      expect(clamped.dy, -120);
    });
  });
}
