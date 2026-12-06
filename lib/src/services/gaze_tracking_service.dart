import 'dart:ui';

class GazeTrackingResult {
  final double horizontalRatio;
  final double verticalRatio;
  final String horizontalDirection;
  final String verticalDirection;
  final String direction;

  const GazeTrackingResult({
    required this.horizontalRatio,
    required this.verticalRatio,
    required this.horizontalDirection,
    required this.verticalDirection,
    required this.direction,
  });
}

class GazeTrackingService {
  static const List<int> leftIris = [468, 469, 470, 471, 472];
  static const List<int> rightIris = [473, 474, 475, 476, 477];

  Offset _center(List<Offset> points, List<int> indices) {
    var x = 0.0;
    var y = 0.0;

    for (final index in indices) {
      x += points[index].dx;
      y += points[index].dy;
    }

    return Offset(x / indices.length, y / indices.length);
  }

  double _horizontal(
    List<Offset> points,
    List<int> iris,
    int cornerA,
    int cornerB,
  ) {
    final center = _center(points, iris);
    final a = points[cornerA].dx;
    final b = points[cornerB].dx;
    final width = (b - a).abs();

    if (width < 0.0001) return 0.5;

    return ((center.dx - (a < b ? a : b)) / width).clamp(0.0, 1.0);
  }

  double _vertical(
    List<Offset> points,
    List<int> iris,
    int upper,
    int lower,
  ) {
    final center = _center(points, iris);
    final top = points[upper].dy;
    final bottom = points[lower].dy;
    final height = (bottom - top).abs();

    if (height < 0.0001) return 0.5;

    return ((center.dy - (top < bottom ? top : bottom)) / height)
        .clamp(0.0, 1.0);
  }

  GazeTrackingResult? analyze(List<Offset> points) {
    if (points.length < 478) return null;

    final leftH = _horizontal(points, leftIris, 33, 133);
    final rightH = _horizontal(points, rightIris, 362, 263);

    final leftV = _vertical(points, leftIris, 159, 145);
    final rightV = _vertical(points, rightIris, 386, 374);

    final h = (leftH + rightH) / 2;
    final v = (leftV + rightV) / 2;

    final horizontalDirection = h < 0.40
        ? 'TRÁI KHUNG HÌNH'
        : h > 0.60
            ? 'PHẢI KHUNG HÌNH'
            : 'CHÍNH GIỮA';

    final verticalDirection = v < 0.35
        ? 'NHÌN LÊN'
        : v > 0.48
            ? 'NHÌN XUỐNG'
            : 'CHÍNH GIỮA';

    final horizontalCenter = h >= 0.40 && h <= 0.60;
    final verticalCenter = v >= 0.35 && v <= 0.65;

    final direction = horizontalCenter && verticalCenter
        ? 'NHÌN CHÍNH GIỮA'
        : [
            if (!verticalCenter) verticalDirection,
            if (!horizontalCenter) horizontalDirection,
          ].join(' · ');

    return GazeTrackingResult(
      horizontalRatio: h,
      verticalRatio: v,
      horizontalDirection: horizontalDirection,
      verticalDirection: verticalDirection,
      direction: direction,
    );
  }
}
