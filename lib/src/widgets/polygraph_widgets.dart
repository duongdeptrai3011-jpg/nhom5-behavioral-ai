import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:mediapipe_face_mesh/mediapipe_face_mesh.dart';

/// 5-Axis Behavioral / Lie-Detection Radar Chart (Spider Chart).
class BehavioralRadarChart extends StatelessWidget {
  final Map<String, double> metrics; // label -> 0.0 .. 1.0
  final Color accentColor;
  final double size;

  const BehavioralRadarChart({
    super.key,
    required this.metrics,
    this.accentColor = const Color(0xFF35D6B0),
    this.size = 210,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RadarChartPainter(
          metrics: metrics,
          accentColor: accentColor,
        ),
      ),
    );
  }
}

class _RadarChartPainter extends CustomPainter {
  final Map<String, double> metrics;
  final Color accentColor;

  _RadarChartPainter({
    required this.metrics,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (metrics.isEmpty) return;

    final entries = metrics.entries.toList();
    final n = entries.length;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 34;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // 4 concentric spider polygons
    for (int ring = 1; ring <= 4; ring++) {
      final r = radius * (ring / 4);
      final path = Path();
      for (int i = 0; i < n; i++) {
        final angle = -math.pi / 2 + (2 * math.pi * i / n);
        final pt = Offset(
          center.dx + r * math.cos(angle),
          center.dy + r * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    // Spokes + Labels
    for (int i = 0; i < n; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / n);
      final endPt = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(center, endPt, axisPaint);

      final pct = (entries[i].value.clamp(0.0, 1.0) * 100).round();
      final labelPainter = TextPainter(
        text: TextSpan(
          text: '${entries[i].key}\n$pct%',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();

      final labelR = radius + 20;
      final lx = center.dx + labelR * math.cos(angle) - labelPainter.width / 2;
      final ly = center.dy + labelR * math.sin(angle) - labelPainter.height / 2;
      labelPainter.paint(canvas, Offset(lx, ly));
    }

    // Data polygon
    final dataPath = Path();
    final vertexPoints = <Offset>[];
    for (int i = 0; i < n; i++) {
      final val = entries[i].value.clamp(0.08, 1.0);
      final angle = -math.pi / 2 + (2 * math.pi * i / n);
      final pt = Offset(
        center.dx + radius * val * math.cos(angle),
        center.dy + radius * val * math.sin(angle),
      );
      vertexPoints.add(pt);
      if (i == 0) {
        dataPath.moveTo(pt.dx, pt.dy);
      } else {
        dataPath.lineTo(pt.dx, pt.dy);
      }
    }
    dataPath.close();

    final fillPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    canvas.drawPath(dataPath, fillPaint);
    canvas.drawPath(dataPath, strokePaint);

    // Glowing vertices
    final dotPaint = Paint()..color = accentColor;
    final innerDot = Paint()..color = Colors.white;
    for (final pt in vertexPoints) {
      canvas.drawCircle(pt, 4.2, dotPaint);
      canvas.drawCircle(pt, 1.8, innerDot);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarChartPainter oldDelegate) => true;
}

/// Real-time scrolling Polygraph / Stress ECG Waveform.
class PolygraphWaveWidget extends StatelessWidget {
  final List<double> samples; // -1.0 .. 1.0 stress/ecg values
  final Color lineColor;
  final double height;

  const PolygraphWaveWidget({
    super.key,
    required this.samples,
    required this.lineColor,
    this.height = 66,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF071118),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: lineColor.withValues(alpha: 0.35)),
        ),
        child: CustomPaint(
          painter: _PolygraphWavePainter(samples: samples, lineColor: lineColor),
        ),
      ),
    );
  }
}

class _PolygraphWavePainter extends CustomPainter {
  final List<double> samples;
  final Color lineColor;

  _PolygraphWavePainter({
    required this.samples,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Oscilloscope grid
    final gridPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.1)
      ..strokeWidth = 0.8;

    for (double y = 12; y < size.height; y += 14) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (double x = 18; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    if (samples.length < 2) return;

    final midY = size.height * 0.52;
    final stepX = size.width / (samples.length - 1);
    final path = Path();

    for (int i = 0; i < samples.length; i++) {
      final x = i * stepX;
      final y = (midY - samples[i].clamp(-1.0, 1.0) * (size.height * 0.42))
          .clamp(4.0, size.height - 4.0);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    // Soft glow under line
    final glowPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    final corePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, corePaint);

    // Live scanning head dot
    final lastY = (midY - samples.last.clamp(-1.0, 1.0) * (size.height * 0.42))
        .clamp(4.0, size.height - 4.0);
    canvas.drawCircle(Offset(size.width - 3, lastY), 3.6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _PolygraphWavePainter oldDelegate) => true;
}

/// Sci-Fi Laser Scan Beam + Target Lock Corners overlay for Camera Preview.
class SciFiScannerOverlay extends StatelessWidget {
  final double scanProgress; // 0.0 .. 1.0
  final bool faceLocked;
  final bool alertMode;
  final bool interrogationActive;

  const SciFiScannerOverlay({
    super.key,
    required this.scanProgress,
    required this.faceLocked,
    required this.alertMode,
    required this.interrogationActive,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _SciFiHudPainter(
          scanProgress: scanProgress,
          faceLocked: faceLocked,
          alertMode: alertMode,
          interrogationActive: interrogationActive,
        ),
      ),
    );
  }
}

class _SciFiHudPainter extends CustomPainter {
  final double scanProgress;
  final bool faceLocked;
  final bool alertMode;
  final bool interrogationActive;

  _SciFiHudPainter({
    required this.scanProgress,
    required this.faceLocked,
    required this.alertMode,
    required this.interrogationActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final hudColor = alertMode
        ? const Color(0xFFFF4D6D)
        : interrogationActive
            ? const Color(0xFFFFB703)
            : faceLocked
                ? const Color(0xFF35D6B0)
                : const Color(0xFF65D9E8);

    // Corner Target-Lock brackets
    final bracketPaint = Paint()
      ..color = hudColor.withValues(alpha: faceLocked ? 0.9 : 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = interrogationActive ? 3.0 : 2.2
      ..strokeCap = StrokeCap.square;

    const pad = 16.0;
    const len = 26.0;

    // Top-left
    canvas.drawLine(const Offset(pad, pad), const Offset(pad + len, pad), bracketPaint);
    canvas.drawLine(const Offset(pad, pad), const Offset(pad, pad + len), bracketPaint);
    // Top-right
    canvas.drawLine(Offset(size.width - pad, pad), Offset(size.width - pad - len, pad), bracketPaint);
    canvas.drawLine(Offset(size.width - pad, pad), Offset(size.width - pad, pad + len), bracketPaint);
    // Bottom-left
    canvas.drawLine(Offset(pad, size.height - pad), Offset(pad + len, size.height - pad), bracketPaint);
    canvas.drawLine(Offset(pad, size.height - pad), Offset(pad, size.height - pad - len), bracketPaint);
    // Bottom-right
    canvas.drawLine(Offset(size.width - pad, size.height - pad), Offset(size.width - pad - len, size.height - pad), bracketPaint);
    canvas.drawLine(Offset(size.width - pad, size.height - pad), Offset(size.width - pad, size.height - pad - len), bracketPaint);

    // Sweeping Laser Scan Beam
    final beamY = pad + (size.height - pad * 2) * scanProgress;
    final beamRect = Rect.fromLTWH(pad, beamY - 14, size.width - pad * 2, 28);
    final beamShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        hudColor.withValues(alpha: 0.0),
        hudColor.withValues(alpha: 0.25),
        hudColor.withValues(alpha: 0.0),
      ],
    ).createShader(beamRect);

    canvas.drawRect(beamRect, Paint()..shader = beamShader);
    canvas.drawLine(
      Offset(pad, beamY),
      Offset(size.width - pad, beamY),
      Paint()
        ..color = hudColor.withValues(alpha: 0.85)
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _SciFiHudPainter oldDelegate) => true;
}

/// Dramatic FBI/CSI Stamp Badge for Lie Detector Verdict.
class VerdictStampBadge extends StatelessWidget {
  final bool isDeceptive;
  final int truthScore;

  const VerdictStampBadge({
    super.key,
    required this.isDeceptive,
    required this.truthScore,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDeceptive ? const Color(0xFFFF4D6D) : const Color(0xFF35D6B0);
    final label = isDeceptive ? 'PHÁT HIỆN NÓI DỐI' : 'XÁC NHẬN TRUNG THỰC';

    return Transform.rotate(
      angle: -0.05,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.35),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isDeceptive ? Icons.warning_amber_rounded : Icons.verified_user_rounded,
                  color: color,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              'CHỈ SỐ TRUNG THỰC: $truthScore%',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Luxury 3D-style metallic silver/white Holographic AI Face Mesh sculpture
/// designed to overlap bold editorial hero typography (BMW iX studio aesthetic).
class HeroAiFaceSculpture extends StatelessWidget {
  final double size;
  final bool online;

  const HeroAiFaceSculpture({
    super.key,
    this.size = 210,
    this.online = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HeroFaceSculpturePainter(online: online),
      ),
    );
  }
}

class _HeroFaceSculpturePainter extends CustomPainter {
  final bool online;
  _HeroFaceSculpturePainter({required this.online});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.54;
    final cy = size.height * 0.50;
    final r = size.width * 0.38;

    // Soft studio radial backlight behind sculpture
    final glowRect = Rect.fromCircle(center: Offset(cx, cy), radius: r * 1.35);
    canvas.drawCircle(
      Offset(cx, cy),
      r * 1.35,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.05),
            Colors.transparent,
          ],
        ).createShader(glowRect),
    );

    // Outer orbital scanner rings
    canvas.drawCircle(
      Offset(cx, cy),
      r * 1.12,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: r * 1.02),
      -0.8,
      2.3,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Sculpted futuristic face silhouette (metallic white/silver gradient)
    final facePath = Path()
      ..moveTo(cx, cy - r * 0.92)
      ..cubicTo(cx + r * 0.72, cy - r * 0.90, cx + r * 0.78, cy - r * 0.10, cx + r * 0.56, cy + r * 0.42)
      ..cubicTo(cx + r * 0.36, cy + r * 0.84, cx + r * 0.14, cy + r * 0.95, cx, cy + r * 0.96)
      ..cubicTo(cx - r * 0.14, cy + r * 0.95, cx - r * 0.36, cy + r * 0.84, cx - r * 0.56, cy + r * 0.42)
      ..cubicTo(cx - r * 0.78, cy - r * 0.10, cx - r * 0.72, cy - r * 0.90, cx, cy - r * 0.92)
      ..close();

    final faceRect = Rect.fromCircle(center: Offset(cx, cy), radius: r);
    canvas.drawPath(
      facePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFF5F7FA).withValues(alpha: 0.92),
            const Color(0xFFAAB2BC).withValues(alpha: 0.78),
            const Color(0xFF3E444C).withValues(alpha: 0.88),
          ],
        ).createShader(faceRect),
    );
    canvas.drawPath(
      facePath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Internal biometric wireframe mesh lines
    final meshPaint = Paint()
      ..color = const Color(0xFF1A1D21).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Vertical symmetry & contour lines
    canvas.drawLine(Offset(cx, cy - r * 0.90), Offset(cx, cy + r * 0.94), meshPaint);
    canvas.drawLine(Offset(cx - r * 0.62, cy - r * 0.16), Offset(cx + r * 0.62, cy - r * 0.16), meshPaint);
    canvas.drawLine(Offset(cx - r * 0.52, cy + r * 0.24), Offset(cx + r * 0.52, cy + r * 0.24), meshPaint);

    // Geometric triangulation facets
    final nodes = <Offset>[
      Offset(cx, cy - r * 0.64),
      Offset(cx - r * 0.32, cy - r * 0.18), // Left eye
      Offset(cx + r * 0.32, cy - r * 0.18), // Right eye
      Offset(cx, cy + r * 0.12),            // Nose bridge
      Offset(cx - r * 0.26, cy + r * 0.46), // Mouth left
      Offset(cx + r * 0.26, cy + r * 0.46), // Mouth right
      Offset(cx, cy + r * 0.78),            // Chin
    ];

    final edges = [
      [0, 1], [0, 2], [1, 2],
      [1, 3], [2, 3], [0, 3],
      [1, 4], [2, 5], [3, 4], [3, 5],
      [4, 5], [4, 6], [5, 6], [3, 6],
    ];
    for (final e in edges) {
      canvas.drawLine(nodes[e[0]], nodes[e[1]], meshPaint);
    }

    // Glowing AI iris / eye sensors
    final irisColor = online ? const Color(0xFF35D6B0) : const Color(0xFFFFB703);
    for (final eye in [nodes[1], nodes[2]]) {
      canvas.drawCircle(eye, 7.5, Paint()..color = const Color(0xFF141618));
      canvas.drawCircle(eye, 4.2, Paint()..color = irisColor);
      canvas.drawCircle(eye, 1.8, Paint()..color = Colors.white);
    }

    // Landmark nodes
    for (final pt in nodes) {
      canvas.drawCircle(pt, 2.3, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroFaceSculpturePainter oldDelegate) =>
      oldDelegate.online != online;
}

/// High-precision Forensic FACS Face Mesh Overlay drawing color-coded
/// anatomical expression zones (Face Oval, Brows AU1/2/4, Eyes + Iris Crosshairs,
/// Nose Symmetry Axis, and Lips AU12/AU25) aligned pixel-perfectly via `landmarkAsOffset`.
class DetailedExpressionMeshPainter extends CustomPainter {
  final FaceMeshResult result;
  final bool mirrorHorizontal;
  final bool isSmiling;
  final bool isForcedSmile;
  final bool isLipPressed;
  final bool isAsymmetric;
  final bool isMouthOpen;
  final bool isBrowFurrowed;
  final bool isBrowRaised;
  final bool isBlinking;
  final bool isGazeAway;

  DetailedExpressionMeshPainter({
    required this.result,
    required this.mirrorHorizontal,
    required this.isSmiling,
    this.isForcedSmile = false,
    this.isLipPressed = false,
    this.isAsymmetric = false,
    required this.isMouthOpen,
    required this.isBrowFurrowed,
    required this.isBrowRaised,
    required this.isBlinking,
    required this.isGazeAway,
  });

  static const _faceOval = [
    10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288,
    397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136,
    172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109, 10,
  ];
  static const _leftEyebrow = [70, 63, 105, 66, 107, 55, 65, 52, 53, 46];
  static const _rightEyebrow = [300, 293, 334, 296, 336, 285, 295, 282, 283, 276];
  static const _leftEye = [33, 7, 163, 144, 145, 153, 154, 155, 133, 173, 157, 158, 159, 160, 161, 246, 33];
  static const _rightEye = [362, 382, 381, 380, 374, 373, 390, 249, 263, 466, 388, 387, 386, 385, 384, 398, 362];
  static const _lipsOuter = [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291, 409, 270, 269, 267, 0, 37, 39, 40, 185, 61];
  static const _lipsInner = [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308, 415, 310, 311, 312, 13, 82, 81, 80, 191, 78];
  static const _noseBridge = [168, 6, 197, 195, 5, 4, 1, 19, 94, 2];

  Offset _pt(int index, Size size) {
    return result.landmarkAsOffset(
      result.landmarks[index],
      targetSize: size,
      clampToBounds: true,
      rotationDegrees: 0,
      mirrorHorizontal: mirrorHorizontal,
    );
  }

  void _drawContour(Canvas canvas, Size size, List<int> indices, Paint paint, {bool close = false}) {
    if (result.landmarks.length < 468) return;
    final path = Path();
    for (int i = 0; i < indices.length; i++) {
      final p = _pt(indices[i], size);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    if (close) path.close();
    canvas.drawPath(path, paint);
  }

  void _drawTag(Canvas canvas, Offset pos, String label, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w900,
          backgroundColor: Colors.black.withValues(alpha: 0.65),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (result.landmarks.length < 468) return;

    // 1. Face Oval contour
    _drawContour(
      canvas,
      size,
      _faceOval,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // 2. Eyebrows (AU4 furrowed = crimson, AU1+2 raised = amber, normal = cyan)
    final browColor = isBrowFurrowed
        ? const Color(0xFFFF4D6D)
        : isBrowRaised
            ? const Color(0xFFFFB703)
            : const Color(0xFF65D9E8);
    final browPaint = Paint()
      ..color = browColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (isBrowFurrowed || isBrowRaised) ? 2.4 : 1.7
      ..strokeCap = StrokeCap.round;
    _drawContour(canvas, size, _leftEyebrow, browPaint);
    _drawContour(canvas, size, _rightEyebrow, browPaint);

    if (isBrowFurrowed || isBrowRaised) {
      final browTop = _pt(9, size);
      _drawTag(
        canvas,
        Offset(browTop.dx, browTop.dy - 18),
        isBrowFurrowed ? ' AU4: CĂNG MÀY ' : ' AU1+2: NHƯỚN MÀY ',
        browColor,
      );
    }

    // 3. Eyes & Iris Crosshairs
    final eyeColor = (isBlinking || isGazeAway)
        ? const Color(0xFFFF4D6D)
        : const Color(0xFF35D6B0);
    final eyePaint = Paint()
      ..color = eyeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9;
    _drawContour(canvas, size, _leftEye, eyePaint);
    _drawContour(canvas, size, _rightEye, eyePaint);

    if (result.landmarks.length >= 478) {
      final irisPaint = Paint()
        ..color = eyeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3;
      for (final idx in const [468, 473]) {
        final c = _pt(idx, size);
        canvas.drawCircle(c, 5.5, irisPaint);
        canvas.drawLine(Offset(c.dx - 8, c.dy), Offset(c.dx + 8, c.dy), irisPaint);
        canvas.drawLine(Offset(c.dx, c.dy - 8), Offset(c.dx, c.dy + 8), irisPaint);
        canvas.drawCircle(c, 2.0, Paint()..color = Colors.white);
      }
    }

    // 4. Nose bridge & Head orientation symmetry axis
    _drawContour(
      canvas,
      size,
      _noseBridge,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    final noseTip = _pt(1, size);
    canvas.drawCircle(noseTip, 3.0, Paint()..color = const Color(0xFF65D9E8));

    // 5. Lips & Mouth corners (AU20 forced grimace / AU24 lip press / AU14 smirk / AU12 smile / AU25 open)
    final lipColor = (isForcedSmile || isLipPressed || isAsymmetric)
        ? const Color(0xFFFF4D6D)
        : isSmiling
            ? const Color(0xFF35D6B0)
            : isMouthOpen
                ? const Color(0xFFFFB703)
                : const Color(0xFF8BE9FD);
    final lipPaint = Paint()
      ..color = lipColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (isForcedSmile || isSmiling || isMouthOpen || isLipPressed) ? 2.2 : 1.5;
    _drawContour(canvas, size, _lipsOuter, lipPaint);
    _drawContour(
      canvas,
      size,
      _lipsInner,
      Paint()
        ..color = lipColor.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    String? mouthTag;
    if (isForcedSmile) {
      mouthTag = ' AU20: CƯỜI GƯỢNG ';
    } else if (isAsymmetric) {
      mouthTag = ' AU14: NHẾCH MÉP ';
    } else if (isLipPressed) {
      mouthTag = ' AU24: MÍM MÔI ';
    } else if (isSmiling) {
      mouthTag = ' AU12: CƯỜI TỰ NHIÊN ';
    } else if (isMouthOpen) {
      mouthTag = ' AU25: MỞ MIỆNG ';
    }
    if (mouthTag != null) {
      final chin = _pt(17, size);
      _drawTag(
        canvas,
        Offset(chin.dx, chin.dy + 10),
        mouthTag,
        lipColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant DetailedExpressionMeshPainter oldDelegate) => true;
}

/// eKYC / Face-ID style Biometric Head & Face Alignment Oval Guide.
/// Highlights Emerald Green when aligned, Amber when waiting to align,
/// and Crimson Red when the subject's head drifts outside the frame.
class FaceAlignmentGuidePainter extends CustomPainter {
  final bool isAligned;
  final bool isDrifted;
  final double lockProgress; // 0.0 .. 1.0 pre-scan lock ring

  FaceAlignmentGuidePainter({
    required this.isAligned,
    required this.isDrifted,
    this.lockProgress = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final ovalRect = Rect.fromCenter(
      center: Offset(size.width * 0.50, size.height * 0.47),
      width: size.width * 0.64,
      height: size.height * 0.62,
    );

    // Subtle dark vignette outside the oval frame so the target zone stands out clearly
    final bgPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(ovalRect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      bgPath,
      Paint()..color = Colors.black.withValues(alpha: isAligned ? 0.24 : 0.48),
    );

    final ringColor = isAligned
        ? const Color(0xFF35D6B0)
        : isDrifted
            ? const Color(0xFFFF4D6D)
            : const Color(0xFFFFB703);

    // Dashed / solid oval guide border
    canvas.drawOval(
      ovalRect,
      Paint()
        ..color = ringColor.withValues(alpha: isAligned ? 0.78 : 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isAligned ? 2.2 : 3.0,
    );

    // Subtle inner center crosshair ticks (top, bottom, left, right of oval)
    final tickPaint = Paint()
      ..color = ringColor.withValues(alpha: 0.85)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(ovalRect.center.dx, ovalRect.top - 6),
      Offset(ovalRect.center.dx, ovalRect.top + 8),
      tickPaint,
    );
    canvas.drawLine(
      Offset(ovalRect.center.dx, ovalRect.bottom - 8),
      Offset(ovalRect.center.dx, ovalRect.bottom + 6),
      tickPaint,
    );
    canvas.drawLine(
      Offset(ovalRect.left - 6, ovalRect.center.dy),
      Offset(ovalRect.left + 8, ovalRect.center.dy),
      tickPaint,
    );
    canvas.drawLine(
      Offset(ovalRect.right - 8, ovalRect.center.dy),
      Offset(ovalRect.right + 6, ovalRect.center.dy),
      tickPaint,
    );

    // Pre-scan lock progress arc around oval
    if (lockProgress > 0.01 && lockProgress < 1.0) {
      canvas.drawArc(
        ovalRect.inflate(5),
        -math.pi / 2,
        2 * math.pi * lockProgress,
        false,
        Paint()
          ..color = const Color(0xFF35D6B0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant FaceAlignmentGuidePainter oldDelegate) =>
      oldDelegate.isAligned != isAligned ||
      oldDelegate.isDrifted != isDrifted ||
      (oldDelegate.lockProgress - lockProgress).abs() > 0.02;
}
