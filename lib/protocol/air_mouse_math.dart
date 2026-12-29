import 'dart:math' as math;

class AirMouseFilter {
  double _gravX = 0.0;
  double _gravY = 0.7071;
  double _gravZ = 0.7071;
  bool _hasGravity = false;

  double _remX = 0.0;
  double _remY = 0.0;

  void updateGravity(double ax, double ay, double az) {
    if (!_hasGravity) {
      _gravX = ax;
      _gravY = ay;
      _gravZ = az;
      _hasGravity = true;
      return;
    }
    const alpha = 0.2;
    _gravX = _gravX + alpha * (ax - _gravX);
    _gravY = _gravY + alpha * (ay - _gravY);
    _gravZ = _gravZ + alpha * (az - _gravZ);
  }

  /// Converts phone gyroscope angular velocity (rad/s) into TV pointer deltas.
  /// Uses the smoothed gravity vector to extract world-vertical yaw so turning
  /// the wrist left/right works naturally whether the phone is flat, tilted 45°,
  /// or held upright.
  ({int dx, int dy})? processGyro({
    required double gx,
    required double gy,
    required double gz,
    required double dtSeconds,
    required double sensitivity,
    double deadzone = 0.035,
  }) {
    final gLen = math.sqrt(_gravX * _gravX + _gravY * _gravY + _gravZ * _gravZ);
    final ux = gLen > 0.001 ? _gravX / gLen : 0.0;
    final uy = gLen > 0.001 ? _gravY / gLen : 0.7071;
    final uz = gLen > 0.001 ? _gravZ / gLen : 0.7071;

    // World-vertical yaw rate (around gravity up-axis). When tilted 20°–60°
    // (uz >= 0.45), prefer in-plane gz when larger so cos(tilt) attenuation and
    // small wrist roll (gy) do not dull or cancel horizontal sweeps.
    final worldYaw = gx * ux + gy * uy + gz * uz;
    final yawRate = (uz >= 0.45 && gz.abs() > worldYaw.abs()) ? gz : worldYaw;
    final pitchRate = gx;

    double applyDeadzone(double rate) {
      final abs = rate.abs();
      if (abs <= deadzone) return 0.0;
      return rate.sign * (abs - deadzone);
    }

    final effYaw = applyDeadzone(yawRate);
    final effPitch = applyDeadzone(pitchRate);
    if (effYaw == 0.0 && effPitch == 0.0) {
      return null;
    }

    final dt = dtSeconds.clamp(0.005, 0.1);
    final accelX = 1.0 + ((effYaw.abs() - 0.6).clamp(0.0, 2.0) * 0.55).clamp(0.0, 0.85);
    final accelY = 1.0 + ((effPitch.abs() - 0.6).clamp(0.0, 2.0) * 0.30).clamp(0.0, 0.50);
    final scaleX = 900.0 * sensitivity * accelX * dt;
    final scaleY = 450.0 * sensitivity * accelY * dt;

    final rawDx = -effYaw * scaleX + _remX;
    final rawDy = -effPitch * scaleY + _remY;

    final intDx = rawDx.truncate().clamp(-120, 120);
    final intDy = rawDy.truncate().clamp(-120, 120);

    _remX = rawDx - intDx;
    _remY = rawDy - intDy;

    if (intDx == 0 && intDy == 0) return null;
    return (dx: intDx, dy: intDy);
  }

  /// Simple accelerometer tilt fallback for devices without a gyroscope.
  ({int dx, int dy})? processTiltFallback({
    required double ax,
    required double ay,
    required double sensitivity,
  }) {
    const tiltDeadzone = 1.6;
    var dx = 0.0;
    var dy = 0.0;
    if (ax.abs() > tiltDeadzone) {
      dx = -ax * 2.2 * sensitivity;
    }
    if ((ay - 4.9).abs() > tiltDeadzone) {
      dy = (ay - 4.9) * 2.2 * sensitivity;
    }
    final intDx = dx.round().clamp(-35, 35);
    final intDy = dy.round().clamp(-35, 35);
    if (intDx == 0 && intDy == 0) return null;
    return (dx: intDx, dy: intDy);
  }

  void reset() {
    _remX = 0.0;
    _remY = 0.0;
  }
}
