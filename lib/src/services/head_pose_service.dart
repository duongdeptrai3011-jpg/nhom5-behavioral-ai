import 'dart:math' as math;
import 'dart:ui';

class HeadPoseResult {
  final double yawIndex;
  final double pitchIndex;
  final double rollDegrees;
  final String yawDirection;
  final String pitchDirection;

  const HeadPoseResult({
    required this.yawIndex,
    required this.pitchIndex,
    required this.rollDegrees,
    required this.yawDirection,
    required this.pitchDirection,
  });
}

class HeadPoseService {
  HeadPoseResult? analyze(List<Offset> points) {
    if (points.length <= 263) return null;

    // FaceMesh landmarks:
    // 33, 263: hai góc ngoài của mắt
    // 1: đầu mũi
    // 10: trán
    // 152: cằm
    final leftEye = points[33];
    final rightEye = points[263];
    final nose = points[1];
    final forehead = points[10];
    final chin = points[152];

    final eyeCenterX = (leftEye.dx + rightEye.dx) / 2;
    final eyeCenterY = (leftEye.dy + rightEye.dy) / 2;

    final eyeWidth = math.sqrt(
      math.pow(rightEye.dx - leftEye.dx, 2) +
          math.pow(rightEye.dy - leftEye.dy, 2),
    );

    final faceHeight = (chin.dy - forehead.dy).abs();

    if (eyeWidth < 0.0001 || faceHeight < 0.0001) {
      return null;
    }

    // Yaw: độ lệch ngang của mũi so với tâm hai mắt.
    final yaw = (nose.dx - eyeCenterX) / eyeWidth;

    // Pitch index: vị trí tương đối của mũi theo chiều dọc khuôn mặt.
    final pitch = (nose.dy - eyeCenterY) / faceHeight;

    // Roll: góc nghiêng đường nối hai góc mắt.
    final roll = math.atan2(
          rightEye.dy - leftEye.dy,
          rightEye.dx - leftEye.dx,
        ) *
        180 /
        math.pi;

    final yawDirection = yaw > 0.12
        ? 'LỆCH PHẢI KHUNG HÌNH'
        : yaw < -0.12
            ? 'LỆCH TRÁI KHUNG HÌNH'
            : 'GẦN CHÍNH DIỆN';

    final pitchDirection = pitch < 0.27
        ? 'NGẨNG (ƯỚC LƯỢNG)'
        : pitch > 0.40
            ? 'CÚI (ƯỚC LƯỢNG)'
            : 'TRUNG TÍNH';

    return HeadPoseResult(
      yawIndex: yaw,
      pitchIndex: pitch,
      rollDegrees: roll,
      yawDirection: yawDirection,
      pitchDirection: pitchDirection,
    );
  }
}
