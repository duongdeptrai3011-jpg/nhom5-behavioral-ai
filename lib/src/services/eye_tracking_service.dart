import 'dart:math' as math;
import 'dart:ui';

class EyeTrackingResult {
  final double leftEar;
  final double rightEar;
  final double averageEar;
  final bool isBlinking;

  const EyeTrackingResult({
    required this.leftEar,
    required this.rightEar,
    required this.averageEar,
    required this.isBlinking,
  });
}

class EyeTrackingService {
  static const double blinkThreshold = 0.20;

  // MediaPipe Face Mesh landmark indices.
  static const List<int> leftEye = [33, 160, 158, 133, 153, 144];
  static const List<int> rightEye = [362, 385, 387, 263, 373, 380];

  double _distance(Offset a, Offset b) {
    return math.sqrt(
      math.pow(a.dx - b.dx, 2) +
      math.pow(a.dy - b.dy, 2),
    );
  }

  double _calculateEar(List<Offset> points, List<int> indices) {
    if (points.length <= indices.reduce(math.max)) {
      return 0;
    }

    final p1 = points[indices[0]];
    final p2 = points[indices[1]];
    final p3 = points[indices[2]];
    final p4 = points[indices[3]];
    final p5 = points[indices[4]];
    final p6 = points[indices[5]];

    final horizontal = _distance(p1, p4);
    if (horizontal == 0) return 0;

    final vertical = _distance(p2, p6) + _distance(p3, p5);

    return vertical / (2 * horizontal);
  }

  EyeTrackingResult analyze(List<Offset> landmarks) {
    final left = _calculateEar(landmarks, leftEye);
    final right = _calculateEar(landmarks, rightEye);
    final average = (left + right) / 2;

    return EyeTrackingResult(
      leftEar: left,
      rightEar: right,
      averageEar: average,
      isBlinking: average > 0 && average < blinkThreshold,
    );
  }
}
