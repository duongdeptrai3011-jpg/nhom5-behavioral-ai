import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mediapipe_face_mesh/mediapipe_face_mesh.dart';
import 'package:mediapipe_face_mesh/face_mesh_painter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../services/eye_tracking_service.dart';
import '../services/head_pose_service.dart';
import '../services/gaze_tracking_service.dart';
import '../services/facial_expression_service.dart';
import '../services/evidence_service.dart';
import '../widgets/polygraph_widgets.dart';

Future<FaceMeshInferencePipeline> createScannerPipeline(
  FaceMeshModel model,
) async {
  final detector = await FaceDetectorProcessor.create(
    model: FaceDetectionModel.shortRange,
  );

  final mesh = await FaceMeshProcessor.create(
    model: model,
    delegate: FaceMeshDelegate.xnnpack,
  );

  return FaceMeshInferencePipeline(
    detector: detector,
    mesh: mesh,
    landmarkSmoothing: const LandmarkSmoothingOptions(),
  );
}

class FaceMeshScannerPanel extends StatefulWidget {
  const FaceMeshScannerPanel({super.key});

  @override
  State<FaceMeshScannerPanel> createState() => _FaceMeshScannerPanelState();
}

class _FaceMeshScannerPanelState extends State<FaceMeshScannerPanel>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  CameraController? _camera;
  FaceMeshIsolatePipeline? _pipeline;

  FaceMeshInferenceResult? _inference;

  String _status = 'Đang khởi tạo AI...';
  String? _error;

  bool _initializing = true;
  bool _startingCamera = false;
  bool _cameraReady = false;
  bool _processing = false;

  int _landmarkCount = 0;

  final EyeTrackingService _eyeTrackingService = EyeTrackingService();
  final HeadPoseService _headPoseService = HeadPoseService();
  final GazeTrackingService _gazeTrackingService = GazeTrackingService();
  final FacialExpressionService _expressionService = FacialExpressionService();

  EyeTrackingResult? _eyeResult;
  HeadPoseResult? _headPoseResult;
  GazeTrackingResult? _gazeResult;
  FacialExpressionResult? _expressionResult;

  int _blinkCount = 0;
  bool _wasBlinking = false;
  DateTime? _lastBlinkAt;
  int _fps = 0;
  DateTime? _lastFrameTime;

  List<CameraDescription> _availableCameras = [];
  int _selectedCameraIndex = 0;

  // --- Live Polygraph & Lie Detection Interrogation State ---
  late final AnimationController _scanBeamCtrl;
  Timer? _waveTimer;
  Timer? _interrogationTimer;
  final List<double> _polygraphSamples = List<double>.filled(64, 0.0, growable: true);
  int _waveTick = 0;

  double _truthScore = 88.0; // 0 .. 100
  double _stressLevel = 0.14; // 0.0 .. 1.0
  bool _interrogating = false;
  int _interrogationSecondsLeft = 6;

  // 5-Question Interrogation Session state
  static const int _totalQuestionsPerSession = 5;
  static const int _secondsPerQuestion = 6;
  List<String> _activeSessionQuestions = [];
  int _currentQuestionStep = 0; // 0 .. 4
  final List<Map<String, dynamic>> _questionResults = [];

  // Per-question & full-session telemetry counters
  int _qStartBlinks = 0;
  int _qTotalFrames = 0;
  int _qGazeAversions = 0;
  int _qHeadTurns = 0;
  int _qTensionSpikes = 0;
  final List<double> _qTruthHistory = [];

  int _sessionStartBlinks = 0;
  int _sessionTotalFrames = 0;
  int _sessionGazeAversions = 0;
  int _sessionHeadTurns = 0;
  int _sessionTensionSpikes = 0;
  final List<double> _sessionTruthHistory = [];

  // Live deep FACS scores (0.0 .. 1.0)
  double _au4Tension = 0.10;
  double _au12Smile = 0.08;
  double _au12BrowRaise = 0.08;
  double _gazeStability = 0.92;
  bool _isGazeAwayLive = false;

  // Previous-frame biometric values for micro-movement / jitter detection
  double? _prevGazeH;
  double? _prevGazeV;
  double? _prevYaw;
  double? _prevMar;
  double? _prevBrow;

  static const MethodChannel _deviceChannel =
      MethodChannel('com.aianalyzer.behavioral_tmp/device');

  // --- Video Upload & Auto Face Alignment Scanning State ---
  bool _videoScanMode = false;
  File? _uploadedVideoFile;
  VideoPlayerController? _videoCtrl;
  Timer? _videoFrameTimer;
  bool _videoFrameBusy = false;
  int _videoLastSampledMs = -1;
  bool _autoAlignVideo = true;
  double _videoAutoScale = 1.0;
  double _videoAutoTx = 0.0;
  double _videoAutoTy = 0.0;
  double? _lastViewportW;
  double? _lastViewportH;

  // --- Biometric Face Alignment Oval Gate & Drift Reminder ---
  bool _isFaceAligned = false;
  bool _hasEverAligned = false;
  bool _waitingForAlignment = false;
  double _alignLockProgress = 0.0;
  String _alignmentHint = 'Đưa khuôn mặt vào chính giữa khung bầu dục';
  int _sessionMisalignedFrames = 0;

  // --- 5 Default + Editable Interrogation Questions (persisted via SharedPreferences) ---
  static const String _prefsQuestionsKey = 'custom_5_interrogation_questions_v1';
  static const List<String> _defaultQuestions = [
    'Bạn có chắc mình đã tự tay làm hết 100% đồ án này không?',
    'Hôm nay bạn có đang che giấu điều gì với mọi người trong phòng không?',
    'Bạn đã từng ngủ gật hoặc lướt điện thoại trong giờ học chưa?',
    'Bạn có từng nói dối "em sắp tới rồi" khi thực tế vẫn đang ở nhà không?',
    'Nếu bây giờ cho 10 điểm môn này, bạn có thấy hoàn toàn xứng đáng không?',
  ];
  List<String> _customQuestions = List<String>.from(_defaultQuestions);

  bool get _isFrontCamera =>
      _camera?.description.lensDirection == CameraLensDirection.front;

  Color get _hudAccentColor {
    if (_truthScore < 52) return const Color(0xFFFF4D6D);
    if (_truthScore < 72) return const Color(0xFFFFB703);
    return const Color(0xFF35D6B0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scanBeamCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _ensureKeepScreenOn();
    _loadSavedQuestions();
    _startPolygraphWaveLoop();
    _initializeAI();
  }

  Future<void> _ensureKeepScreenOn() async {
    try {
      await _deviceChannel.invokeMethod('setKeepScreenOn', {'enabled': true});
    } catch (_) {}
  }

  Future<void> _loadSavedQuestions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_prefsQuestionsKey);
      if (saved != null && saved.length == _totalQuestionsPerSession && mounted) {
        setState(() => _customQuestions = saved);
      }
    } catch (_) {}
  }

  Future<void> _saveCustomQuestions(List<String> questions) async {
    setState(() => _customQuestions = questions);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsQuestionsKey, questions);
    } catch (_) {}
  }

  void _openEditQuestionsDialog() {
    final controllers = List.generate(
      _totalQuestionsPerSession,
      (i) => TextEditingController(
        text: i < _customQuestions.length ? _customQuestions[i] : _defaultQuestions[i],
      ),
    );

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1D21),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF35D6B0), width: 1),
        ),
        title: const Row(
          children: [
            Icon(Icons.edit_note_rounded, color: Color(0xFF35D6B0)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'CHỈNH SỬA 5 CÂU HỎI THẨM VẤN',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(_totalQuestionsPerSession, (i) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: controllers[i],
                    maxLines: 2,
                    minLines: 1,
                    style: const TextStyle(fontSize: 12.5, color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Câu hỏi ${i + 1}',
                      labelStyle: const TextStyle(color: Color(0xFF35D6B0), fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF24272B),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              for (int i = 0; i < _totalQuestionsPerSession; i++) {
                controllers[i].text = _defaultQuestions[i];
              }
            },
            child: const Text('MẶC ĐỊNH', style: TextStyle(color: Colors.white60, fontSize: 12)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('HỦY', style: TextStyle(color: Colors.white54, fontSize: 12)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF35D6B0),
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              final updated = <String>[];
              for (int i = 0; i < _totalQuestionsPerSession; i++) {
                final text = controllers[i].text.trim();
                updated.add(text.isEmpty ? _defaultQuestions[i] : text);
              }
              await _saveCustomQuestions(updated);
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✓ Đã lưu bộ 5 câu hỏi thẩm vấn mới!'),
                  backgroundColor: Color(0xFF135A46),
                ),
              );
            },
            child: const Text('LƯU 5 CÂU', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  void _evaluateFaceAlignment(FaceMeshResult? mesh, HeadPoseResult? headPose) {
    if (mesh == null || mesh.landmarks.length < 468) {
      _isFaceAligned = false;
      _alignLockProgress = (_alignLockProgress - 0.15).clamp(0.0, 1.0);
      _alignmentHint = _hasEverAligned
          ? 'ĐẦU BỊ LỆCH! Đưa đầu thẳng lại vào khung hình'
          : 'Đưa khuôn mặt thẳng vào chính giữa khung bầu dục';
      if (_interrogating) _sessionMisalignedFrames++;
      return;
    }

    const unit = Size(1.0, 1.0);
    Offset pt(int i) => mesh.landmarkAsOffset(
          mesh.landmarks[i],
          targetSize: unit,
          clampToBounds: false,
          rotationDegrees: 0,
          mirrorHorizontal: _isFrontCamera,
        );

    final forehead = pt(10);
    final chin = pt(152);
    final leftCheek = pt(234);
    final rightCheek = pt(454);

    final cx = (leftCheek.dx + rightCheek.dx) / 2;
    final cy = (forehead.dy + chin.dy) / 2;
    final faceH = (chin.dy - forehead.dy).abs();

    // Kiểm tra độ thẳng của đầu (nghiêng roll, quay ngang yaw, cúi/ngẩng pitch)
    final rollAbs = headPose?.rollDegrees.abs() ?? 0.0;
    final yawAbs = headPose?.yawIndex.abs() ?? 0.0;
    final pitchVal = headPose?.pitchIndex ?? 0.33;

    bool aligned = true;
    String hint = '✓ ĐẦU ĐÃ THẲNG · ĐANG QUÉT BIỂU CẢM';

    if (faceH < 0.24) {
      aligned = false;
      hint = 'Đưa mặt lại gần khung bầu dục hơn';
    } else if (faceH > 0.74) {
      aligned = false;
      hint = 'Đưa mặt ra xa khung hình một chút';
    } else if ((cx - 0.50).abs() > 0.14 || (cy - 0.47).abs() > 0.15) {
      aligned = false;
      hint = _hasEverAligned
          ? 'ĐẦU BỊ LỆCH! Căn chỉnh mặt lại vào giữa khung hình'
          : 'Căn chỉnh đầu vào chính giữa khung bầu dục';
    } else if (rollAbs > 8.5) {
      aligned = false;
      hint = 'ĐẦU BỊ NGHIÊNG! Giữ đầu thẳng rồi mới quét';
    } else if (yawAbs > 0.12) {
      aligned = false;
      hint = 'MẶT BỊ QUAY LỆCH! Nhìn thẳng vào khung hình';
    } else if (pitchVal < 0.22 || pitchVal > 0.45) {
      aligned = false;
      hint = 'Giữ đầu thẳng, tránh cúi hoặc ngẩng quá mức';
    }

    _isFaceAligned = aligned;
    _alignmentHint = hint;

    if (aligned) {
      _hasEverAligned = true;
      if (_waitingForAlignment) {
        _alignLockProgress = (_alignLockProgress + 0.16).clamp(0.0, 1.0);
        if (_alignLockProgress >= 1.0) {
          _waitingForAlignment = false;
          _beginFiveQuestionSession();
        }
      }
    } else {
      if (_waitingForAlignment) {
        _alignLockProgress = (_alignLockProgress - 0.12).clamp(0.0, 1.0);
      }
      if (_interrogating) {
        _sessionMisalignedFrames++;
      }
    }
  }

  void _startPolygraphWaveLoop() {
    _waveTimer?.cancel();
    _waveTimer = Timer.periodic(const Duration(milliseconds: 75), (_) {
      if (!mounted) return;
      _waveTick++;
      // Compute synthetic ECG spike modulated by live stress level
      final phase = _waveTick % 16;
      double val = 0.0;
      final amp = _cameraReady && _landmarkCount > 0
          ? (0.25 + _stressLevel * 0.72)
          : 0.14;

      if (phase == 5) {
        val = amp * 0.95;
      } else if (phase == 6) {
        val = -amp * 0.55;
      } else if (phase == 7) {
        val = amp * 0.28;
      } else {
        val = math.sin(_waveTick * 0.55) * (0.04 + _stressLevel * 0.18);
      }

      // Only gently decay wave visual amplitude; DO NOT pull _truthScore back up to 92%!
      if (_cameraReady && _landmarkCount > 0) {
        _stressLevel = (_stressLevel * 0.985).clamp(0.10, 0.98);
      } else if (_videoScanMode && _landmarkCount > 0) {
        _stressLevel = (_stressLevel * 0.985).clamp(0.10, 0.98);
      }

      setState(() {
        _polygraphSamples.removeAt(0);
        _polygraphSamples.add(val);
      });
    });
  }

  Future<void> _pickAndScanVideo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp4', 'mov', 'mkv', 'webm', 'm4v'],
    );
    final path = result?.files.single.path;
    if (path == null || !mounted) return;

    await _stopCamera();
    _videoFrameTimer?.cancel();
    await _videoCtrl?.dispose();

    final file = File(path);
    final ctrl = VideoPlayerController.file(file);
    try {
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.play();
    } catch (e) {
      await ctrl.dispose();
      if (mounted) {
        setState(() => _error = 'Không thể mở video: $e');
      }
      return;
    }

    if (!mounted) {
      await ctrl.dispose();
      return;
    }

    setState(() {
      _videoScanMode = true;
      _uploadedVideoFile = file;
      _videoCtrl = ctrl;
      _videoLastSampledMs = -1;
      _videoAutoScale = 1.0;
      _videoAutoTx = 0.0;
      _videoAutoTy = 0.0;
      _inference = null;
      _landmarkCount = 0;
      _hasEverAligned = false;
      _isFaceAligned = false;
      _error = null;
      _status = 'Đang quét & tự động căn chỉnh khuôn mặt từ video...';
    });

    _videoFrameTimer = Timer.periodic(
      const Duration(milliseconds: 180),
      (_) => _processCurrentVideoFrame(),
    );
  }

  Future<void> _switchToLiveCamera() async {
    _videoFrameTimer?.cancel();
    _videoFrameTimer = null;
    final ctrl = _videoCtrl;
    _videoCtrl = null;
    if (ctrl != null) {
      await ctrl.dispose();
    }
    try {
      await _deviceChannel.invokeMethod('releaseVideoRetriever');
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _videoScanMode = false;
      _uploadedVideoFile = null;
      _videoAutoScale = 1.0;
      _videoAutoTx = 0.0;
      _videoAutoTy = 0.0;
      _inference = null;
      _landmarkCount = 0;
      _hasEverAligned = false;
      _isFaceAligned = false;
      _alignmentHint = 'Đưa khuôn mặt vào chính giữa khung bầu dục';
    });

    await _startCamera();
  }

  Future<void> _processCurrentVideoFrame() async {
    if (!mounted || !_videoScanMode || _videoFrameBusy) return;
    final pipeline = _pipeline;
    final ctrl = _videoCtrl;
    final file = _uploadedVideoFile;
    if (pipeline == null || pipeline.isBusy || ctrl == null || file == null || !ctrl.value.isInitialized) {
      return;
    }

    final posMs = ctrl.value.position.inMilliseconds;
    if (!ctrl.value.isPlaying && posMs == _videoLastSampledMs && _inference != null) {
      return;
    }

    _videoFrameBusy = true;
    _videoLastSampledMs = posMs;

    try {
      final res = await _deviceChannel.invokeMapMethod<String, dynamic>(
        'getVideoFrameRgba',
        {
          'path': file.path,
          'timeMs': posMs,
          'maxDim': 384,
        },
      );
      if (!mounted || !_videoScanMode || res == null) return;

      final w = (res['width'] as num).toInt();
      final h = (res['height'] as num).toInt();
      final rgba = res['rgba'] as Uint8List;

      final frame = FaceMeshImage(
        pixels: rgba,
        width: w,
        height: h,
        pixelFormat: FaceMeshPixelFormat.rgba,
      );

      final inference = await pipeline.process(frame, rotationDegrees: 0);
      if (!mounted || !_videoScanMode) return;

      final landmarks = inference.meshResult?.landmarks;
      final count = landmarks?.length ?? 0;

      EyeTrackingResult? eyeResult;
      HeadPoseResult? headPose;
      FacialExpressionResult? expressionResult;
      GazeTrackingResult? gazeResult;

      if (landmarks != null && count >= 468) {
        final points = landmarks
            .map((l) => Offset(l.x, l.y))
            .toList(growable: false);
        eyeResult = _eyeTrackingService.analyze(points);
        headPose = _headPoseService.analyze(points);
        expressionResult = _expressionService.analyze(points);
        if (count >= 478) {
          gazeResult = _gazeTrackingService.analyze(points);
        }

        // Tự động phóng to & dịch chuyển để căn chỉnh khuôn mặt vào chính giữa khung bầu dục
        if (_autoAlignVideo &&
            _lastViewportW != null &&
            _lastViewportH != null &&
            ctrl.value.size.width > 0 &&
            ctrl.value.size.height > 0) {
          final vw = _lastViewportW!;
          final vh = _lastViewportH!;
          final videoW = ctrl.value.size.width;
          final videoH = ctrl.value.size.height;
          final baseScale = math.min(vw / videoW, vh / videoH);
          final dispW = videoW * baseScale;
          final dispH = videoH * baseScale;

          final unitMesh = inference.meshResult!;
          Offset pt(int idx) => unitMesh.landmarkAsOffset(
                unitMesh.landmarks[idx],
                targetSize: const Size(1.0, 1.0),
                clampToBounds: false,
                rotationDegrees: 0,
                mirrorHorizontal: false,
              );

          final forehead = pt(10);
          final chin = pt(152);
          final leftCheek = pt(234);
          final rightCheek = pt(454);

          final fx = (leftCheek.dx + rightCheek.dx) / 2;
          final fy = (forehead.dy + chin.dy) / 2;
          final fh = (chin.dy - forehead.dy).abs().clamp(0.12, 0.90);

          final faceHeightPx = fh * dispH;
          final desiredScale = ((0.44 * vh) / math.max(12.0, faceHeightPx)).clamp(1.0, 3.0);
          final desiredTx = (-(fx - 0.5) * dispW * desiredScale).clamp(-vw * 0.95, vw * 0.95);
          final desiredTy = ((0.47 * vh - 0.5 * vh) - (fy - 0.5) * dispH * desiredScale)
              .clamp(-vh * 0.95, vh * 0.95);

          _videoAutoScale = _videoAutoScale * 0.62 + desiredScale * 0.38;
          _videoAutoTx = _videoAutoTx * 0.62 + desiredTx * 0.38;
          _videoAutoTy = _videoAutoTy * 0.62 + desiredTy * 0.38;
        }
      }

      final blinking = eyeResult?.isBlinking ?? false;
      final lastBlink = _lastBlinkAt;
      bool blinkedNow = false;
      if (blinking &&
          !_wasBlinking &&
          (lastBlink == null ||
              DateTime.now().difference(lastBlink).inMilliseconds >= 180)) {
        _blinkCount++;
        _lastBlinkAt = DateTime.now();
        blinkedNow = true;
      }
      _wasBlinking = blinking;

      if (count >= 468 && _autoAlignVideo) {
        _isFaceAligned = true;
        _hasEverAligned = true;
        _alignmentHint = '✓ ĐÃ TỰ ĐỘNG CĂN KHUÔN MẶT VÀO KHUNG';
        if (_waitingForAlignment) {
          _alignLockProgress = (_alignLockProgress + 0.35).clamp(0.0, 1.0);
          if (_alignLockProgress >= 1.0) {
            _waitingForAlignment = false;
            _beginFiveQuestionSession();
          }
        }
      } else {
        _evaluateFaceAlignment(inference.meshResult, headPose);
      }

      if (count >= 468) {
        _updateLiveLieTelemetry(
          eye: eyeResult,
          head: headPose,
          gaze: gazeResult,
          expr: expressionResult,
          blinkedNow: blinkedNow,
        );
      }

      setState(() {
        _inference = inference;
        _landmarkCount = count;
        _eyeResult = eyeResult;
        _headPoseResult = headPose;
        _expressionResult = expressionResult;
        _gazeResult = gazeResult;
        _status = count >= 468
            ? 'Đang phân tích khuôn mặt từ video'
            : 'Đang tìm khuôn mặt trong video...';
      });
    } catch (e) {
      debugPrint('Video frame scan error: $e');
    } finally {
      _videoFrameBusy = false;
    }
  }

  void _updateLiveLieTelemetry({
    required EyeTrackingResult? eye,
    required HeadPoseResult? head,
    required GazeTrackingResult? gaze,
    required FacialExpressionResult? expr,
    required bool blinkedNow,
  }) {
    // Hiệu chuẩn độ nhạy cân bằng theo đúng cảm biến thực tế:
    // - Nhìn chính diện, đầu thẳng, bình tĩnh => TRUNG THỰC (80-92%)
    // - Liếc mắt, quay/nghiêng đầu, nhíu/nhướn mày, mở miệng hoặc chớp mắt nhanh => Tụt về NGHI NGỜ / NÓI DỐI
    // Phát hiện cả chuyển động rõ lẫn VI CHUYỂN ĐỘNG (micro-jitter) khi đang trả lời nói dối
    final gazeH = gaze?.horizontalRatio ?? 0.5;
    final gazeV = gaze?.verticalRatio ?? 0.5;
    final yaw = head?.yawIndex ?? 0.0;
    final roll = head?.rollDegrees ?? 0.0;
    final mar = expr?.mouthAspectRatio ?? 0.0;
    final brow = expr?.browRaiseRatio ?? 0.25;

    final dGaze = (_prevGazeH == null ? 0.0 : (gazeH - _prevGazeH!).abs()) +
        (_prevGazeV == null ? 0.0 : (gazeV - _prevGazeV!).abs());
    final dYaw = _prevYaw == null ? 0.0 : (yaw - _prevYaw!).abs();
    final dMar = _prevMar == null ? 0.0 : (mar - _prevMar!).abs();
    final dBrow = _prevBrow == null ? 0.0 : (brow - _prevBrow!).abs();

    _prevGazeH = gazeH;
    _prevGazeV = gazeV;
    _prevYaw = yaw;
    _prevMar = mar;
    _prevBrow = brow;

    final isGazeAway = gaze != null &&
        (!gaze.direction.contains('CHÍNH GIỮA') ||
            gazeH < 0.43 ||
            gazeH > 0.57 ||
            gazeV < 0.36 ||
            gazeV > 0.58 ||
            dGaze > 0.032);
    final isHeadTurned = head != null &&
        (yaw.abs() > 0.08 || roll.abs() > 7.5 || dYaw > 0.018);
    final isTense = expr != null &&
        (expr.isBrowFurrowed ||
            expr.isBrowRaised ||
            expr.isForcedSmile ||
            expr.isLipPressed ||
            expr.isAsymmetric ||
            expr.isMouthOpen ||
            mar > 0.14 ||
            dMar > 0.045 ||
            dBrow > 0.016);

    _isGazeAwayLive = isGazeAway;

    // Update Deep FACS live intensity bars (0.0 .. 1.0)
    if (expr != null) {
      final rawAu4 = ((0.35 - expr.browFurrowRatio) / 0.14).clamp(0.05, 0.98);
      final rawAu12Raise = ((expr.browRaiseRatio - 0.22) / 0.14).clamp(0.05, 0.98);
      final rawSmile = ((expr.smileRatio - 0.40) / 0.20).clamp(0.05, 0.98);
      _au4Tension = _au4Tension * 0.72 + rawAu4 * 0.28;
      _au12BrowRaise = _au12BrowRaise * 0.72 + rawAu12Raise * 0.28;
      _au12Smile = _au12Smile * 0.72 + rawSmile * 0.28;
    }
    _gazeStability = (_gazeStability * 0.78 + (isGazeAway || isHeadTurned ? 0.16 : 0.94) * 0.22)
        .clamp(0.10, 0.98);

    double instantStress = 0.10;
    if (blinkedNow) {
      instantStress += 0.40;
    }
    if (isGazeAway) {
      instantStress += 0.48;
      if (_interrogating) {
        _sessionGazeAversions++;
        _qGazeAversions++;
      }
    }
    if (isHeadTurned) {
      instantStress += 0.42;
      if (_interrogating) {
        _sessionHeadTurns++;
        _qHeadTurns++;
      }
    }
    if (isTense) {
      instantStress += 0.40;
      if (_interrogating) {
        _sessionTensionSpikes++;
        _qTensionSpikes++;
      }
    }

    instantStress = instantStress.clamp(0.10, 0.98);
    // Asymmetric smoothing: rises fast when stress/lie cues appear, recovers slowly
    final alpha = instantStress > _stressLevel ? 0.42 : 0.10;
    _stressLevel = (_stressLevel * (1 - alpha) + instantStress * alpha).clamp(0.10, 0.98);
    final targetTruth = (95.0 - _stressLevel * 82.0).clamp(16.0, 94.0);
    _truthScore = (_truthScore * 0.68 + targetTruth * 0.32).clamp(16.0, 94.0);

    if (_interrogating) {
      _sessionTotalFrames++;
      _qTotalFrames++;
      _sessionTruthHistory.add(_truthScore);
      _qTruthHistory.add(_truthScore);
      if (instantStress >= 0.45) {
        HapticFeedback.selectionClick();
      }
    }
  }

  void _resetCurrentQuestionCounters() {
    _qStartBlinks = _blinkCount;
    _qTotalFrames = 0;
    _qGazeAversions = 0;
    _qHeadTurns = 0;
    _qTensionSpikes = 0;
    _qTruthHistory.clear();
  }

  void _recordCurrentQuestionResult() {
    if (_currentQuestionStep >= _activeSessionQuestions.length) return;
    final qText = _activeSessionQuestions[_currentQuestionStep];
    final qBlinks = (_blinkCount - _qStartBlinks).clamp(0, 99);
    final qFrames = math.max(1, _qTotalFrames);
    final qGazeRatio = (_qGazeAversions / qFrames).clamp(0.0, 1.0);
    final qHeadRatio = (_qHeadTurns / qFrames).clamp(0.0, 1.0);
    final qTensionRatio = (_qTensionSpikes / qFrames).clamp(0.0, 1.0);
    final qBlinkPenalty = qBlinks >= 2 ? ((qBlinks - 1) * 7.5).clamp(0.0, 26.0) : 0.0;

    final qAnomaly = qGazeRatio * 55.0 + qHeadRatio * 48.0 + qTensionRatio * 38.0 + qBlinkPenalty;
    final qRatioTruth = (92.0 - qAnomaly).clamp(18.0, 95.0);
    final qAvgTruth = _qTruthHistory.isEmpty
        ? _truthScore
        : _qTruthHistory.reduce((a, b) => a + b) / _qTruthHistory.length;
    final qFinal = (qRatioTruth * 0.70 + qAvgTruth * 0.30).clamp(18.0, 95.0).round();

    String note;
    if (qGazeRatio >= 0.28) {
      note = 'Đảo mắt né tránh (${(qGazeRatio * 100).round()}%)';
    } else if (qHeadRatio >= 0.25) {
      note = 'Quay/nghiêng đầu bất thường';
    } else if (qBlinks >= 3) {
      note = 'Chớp mắt dồn dập ($qBlinks lần)';
    } else if (qTensionRatio >= 0.28) {
      note = 'Căng cơ mày / biểu cảm áp lực';
    } else {
      note = 'Ánh nhìn & cơ mặt ổn định';
    }

    _questionResults.add({
      'index': _currentQuestionStep + 1,
      'question': qText,
      'truth_score': qFinal,
      'is_deceptive': qFinal < 68,
      'note': note,
    });
  }

  void _advanceQuestion() {
    _recordCurrentQuestionResult();
    if (_currentQuestionStep + 1 >= _activeSessionQuestions.length) {
      _interrogationTimer?.cancel();
      _finishInterrogation();
    } else {
      HapticFeedback.mediumImpact();
      setState(() {
        _currentQuestionStep++;
        _interrogationSecondsLeft = _secondsPerQuestion;
      });
      _resetCurrentQuestionCounters();
    }
  }

  Future<void> _startInterrogation() async {
    if (!_videoScanMode && !_cameraReady) {
      await _startCamera();
      if (!_cameraReady || !mounted) return;
    }

    // Require head & face aligned inside the oval frame before starting the scan!
    if (!_isFaceAligned) {
      HapticFeedback.mediumImpact();
      setState(() {
        _waitingForAlignment = true;
        _alignLockProgress = 0.0;
      });
      return;
    }

    _beginFiveQuestionSession();
  }

  void _beginFiveQuestionSession() {
    final picked = List<String>.from(_customQuestions);
    HapticFeedback.heavyImpact();
    _interrogationTimer?.cancel();
    setState(() {
      _waitingForAlignment = false;
      _alignLockProgress = 1.0;
      _interrogating = true;
      _activeSessionQuestions = picked;
      _currentQuestionStep = 0;
      _interrogationSecondsLeft = _secondsPerQuestion;
      _questionResults.clear();
      _sessionStartBlinks = _blinkCount;
      _sessionTotalFrames = 0;
      _sessionMisalignedFrames = 0;
      _sessionGazeAversions = 0;
      _sessionHeadTurns = 0;
      _sessionTensionSpikes = 0;
      _sessionTruthHistory.clear();
      _truthScore = 88.0;
      _stressLevel = 0.12;
    });
    _resetCurrentQuestionCounters();

    _interrogationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_interrogationSecondsLeft <= 1) {
        _advanceQuestion();
      } else {
        setState(() => _interrogationSecondsLeft--);
        if (_interrogationSecondsLeft <= 2) {
          HapticFeedback.lightImpact();
        }
      }
    });
  }

  void _cancelInterrogation() {
    _interrogationTimer?.cancel();
    setState(() {
      _interrogating = false;
      _waitingForAlignment = false;
      _alignLockProgress = 0.0;
    });
  }

  void _finishInterrogation() {
    HapticFeedback.heavyImpact();
    setState(() => _interrogating = false);

    final sessionBlinks = (_blinkCount - _sessionStartBlinks).clamp(0, 99);
    final totalFrames = math.max(1, _sessionTotalFrames);
    final gazeRatio = (_sessionGazeAversions / totalFrames).clamp(0.0, 1.0);
    final headRatio = (_sessionHeadTurns / totalFrames).clamp(0.0, 1.0);
    final tensionRatio = (_sessionTensionSpikes / totalFrames).clamp(0.0, 1.0);
    final blinkPenalty = sessionBlinks >= 3 ? ((sessionBlinks - 2) * 6.5).clamp(0.0, 28.0) : 0.0;

    final anomalyScore =
        gazeRatio * 55.0 +
        headRatio * 48.0 +
        tensionRatio * 38.0 +
        blinkPenalty;

    final ratioTruth = (92.0 - anomalyScore).clamp(18.0, 95.0);

    final avgTruth = _sessionTruthHistory.isEmpty
        ? _truthScore
        : _sessionTruthHistory.reduce((a, b) => a + b) / _sessionTruthHistory.length;

    final finalTruth = (ratioTruth * 0.70 + avgTruth * 0.30).clamp(18.0, 95.0).round();
    final isDeceptive = finalTruth < 68;

    final confidenceVal = (1.0 - headRatio * 0.75).clamp(0.32, 0.96);
    final calmVal = (1.0 - (sessionBlinks / 12.0)).clamp(0.30, 0.95);
    final focusVal = (1.0 - gazeRatio * 0.85).clamp(0.25, 0.96);
    final stabilityVal = (1.0 - tensionRatio * 0.80).clamp(0.30, 0.95);

    final radarMetrics = <String, double>{
      'Trung thực': finalTruth / 100.0,
      'Tự tin': confidenceVal,
      'Bình tĩnh': calmVal,
      'Tập trung': focusVal,
      'Kiên định': stabilityVal,
    };

    final gazePct = (gazeRatio * 100).round();
    final directPct = 100 - gazePct;
    final reasons = <String>[
      sessionBlinks >= 6
          ? 'Tần suất chớp mắt tăng cao ($sessionBlinks lần / 10 giây) — dấu hiệu áp lực tâm lý.'
          : 'Nhịp chớp mắt ổn định ($sessionBlinks lần / 10 giây) — phản xạ sinh lý tự nhiên.',
      gazeRatio >= 0.30
          ? 'Đảo mắt né tránh ánh nhìn ở $gazePct% thời lượng phiên thẩm vấn.'
          : 'Duy trì ánh nhìn chính diện $directPct% thời lượng — giao tiếp mắt vững vàng.',
      tensionRatio >= 0.25 || headRatio >= 0.28
          ? 'Ghi nhận vi biểu cảm nhíu mày / xoay đầu lệch trục (${(math.max(tensionRatio, headRatio) * 100).round()}% khung hình).'
          : 'Tư thế đầu và cơ mặt thả lỏng, khớp với trạng thái tự tin.',
    ];

    final question = 'Phiên thẩm vấn ${_questionResults.length} câu hỏi';
    _showVerdictDialog(
      question: question,
      truthScore: finalTruth,
      isDeceptive: isDeceptive,
      radarMetrics: radarMetrics,
      reasons: reasons,
      sessionBlinks: sessionBlinks,
      questionResults: List<Map<String, dynamic>>.from(_questionResults),
    );
  }

  void _showVerdictDialog({
    required String question,
    required int truthScore,
    required bool isDeceptive,
    required Map<String, double> radarMetrics,
    required List<String> reasons,
    required int sessionBlinks,
    required List<Map<String, dynamic>> questionResults,
  }) {
    final accent = isDeceptive ? const Color(0xFFFF4D6D) : const Color(0xFF35D6B0);
    final lieCount = questionResults.where((q) => q['is_deceptive'] == true).length;

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF141618),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: accent.withValues(alpha: 0.7), width: 1.8),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'HỒ SƠ GIÁM ĐỊNH THẨM VẤN (${questionResults.length} CÂU)',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: Colors.white60,
                ),
              ),
              const SizedBox(height: 10),
              VerdictStampBadge(
                isDeceptive: isDeceptive,
                truthScore: truthScore,
              ),
              const SizedBox(height: 8),
              Text(
                lieCount > 0
                    ? 'Phát hiện dấu hiệu nói dối ở $lieCount/${questionResults.length} câu hỏi'
                    : 'Cả ${questionResults.length}/${questionResults.length} câu hỏi đều ổn định & trung thực',
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_sessionMisalignedFrames > 5 || !_isFaceAligned) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFB703).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFFB703).withValues(alpha: 0.65)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Color(0xFFFFB703), size: 16),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Nhắc nhở: Đầu của bạn bị lệch khỏi khung hình trong/sau khi quét. Vui lòng căn lại mặt vào giữa khung bầu dục để đạt độ chính xác cao nhất!',
                          style: TextStyle(fontSize: 11, color: Color(0xFFFFD166), height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              BehavioralRadarChart(
                metrics: radarMetrics,
                accentColor: accent,
                size: 205,
              ),
              const SizedBox(height: 12),
              // Per-question 5-row forensic breakdown!
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'CHI TIẾT TỪNG CÂU HỎI',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: Colors.white60,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ...questionResults.map((q) {
                final qLie = q['is_deceptive'] == true;
                final qColor = qLie ? const Color(0xFFFF4D6D) : const Color(0xFF35D6B0);
                return Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2226),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: qColor.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Câu ${q['index']}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: qColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${qLie ? "NÓI DỐI" : "TRUNG THỰC"} · ${q['truth_score']}%',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: qColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        q['question'].toString(),
                        style: const TextStyle(fontSize: 11.5, color: Colors.white70, height: 1.3),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '• ${q['note']}',
                        style: TextStyle(fontSize: 10.5, color: qColor.withValues(alpha: 0.9)),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'PHÂN TÍCH SINH TRẮC HỌC TỔNG HỢP',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: Colors.white60,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ...reasons.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isDeceptive ? Icons.bolt_rounded : Icons.check_circle_outline,
                        color: accent,
                        size: 15,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          r,
                          style: const TextStyle(fontSize: 11.5, color: Colors.white70, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await EvidenceService.registerRecord(
                          'ThamVan5Cau_${isDeceptive ? "NOI_DOI" : "TRUNG_THUC"}_${truthScore}pct_${DateTime.now().millisecondsSinceEpoch}',
                          {
                            'summary': question,
                            'verdict': isDeceptive ? 'PHÁT HIỆN NÓI DỐI' : 'XÁC NHẬN TRUNG THỰC',
                            'truth_score': truthScore,
                            'radar_metrics': radarMetrics,
                            'blinks_total': sessionBlinks,
                            'gaze_aversions': _sessionGazeAversions,
                            'questions': questionResults,
                            'reasons': reasons,
                          },
                          kind: 'polygraph_dossier',
                        );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('✓ Đã lưu Hồ sơ Thẩm vấn 5 câu vào Kho chứng cứ!'),
                            backgroundColor: Color(0xFF135A46),
                          ),
                        );
                      },
                      icon: const Icon(Icons.shield_outlined, size: 15),
                      label: const Text('LƯU KHO', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _startInterrogation();
                      },
                      style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black),
                      icon: const Icon(Icons.replay_rounded, size: 15),
                      label: const Text('HỎI 5 CÂU MỚI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _initializeAI() async {
    try {
      final pipeline = await FaceMeshIsolatePipeline.spawn(
        createScannerPipeline,
        FaceMeshModel.v2,
      );

      if (!mounted) {
        await pipeline.close();
        return;
      }

      _pipeline = pipeline;

      try {
        _availableCameras = await availableCameras();
        if (_availableCameras.isNotEmpty) {
          final frontIdx = _availableCameras.indexWhere(
            (c) => c.lensDirection == CameraLensDirection.front,
          );
          _selectedCameraIndex = frontIdx >= 0 ? frontIdx : 0;
        }
      } catch (_) {}

      setState(() {
        _initializing = false;
        _status = 'Máy quét đã sẵn sàng';
      });

      // Tự động mở camera ngay khi vào tab Quét mặt
      if (!_videoScanMode && _availableCameras.isNotEmpty) {
        unawaited(_startCamera());
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _initializing = false;
        _error = 'Không thể khởi tạo máy quét: $e';
        _status = 'Khởi tạo máy quét thất bại';
      });
    }
  }

  Future<void> _startCamera() async {
    if (_startingCamera || _cameraReady || _pipeline == null) return;

    setState(() {
      _startingCamera = true;
      _error = null;
      _status = 'Đang mở camera...';
    });

    CameraController? controller;

    try {
      if (_availableCameras.isEmpty) {
        _availableCameras = await availableCameras();
      }

      if (_availableCameras.isEmpty) {
        throw Exception('Không tìm thấy camera trên thiết bị');
      }

      final selected = _availableCameras[_selectedCameraIndex];

      controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup:
            Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.nv21,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      _camera = controller;
      await controller.startImageStream(_onCameraFrame);

      setState(() {
        _cameraReady = true;
        _status = 'Đang quét trực tiếp';
      });
    } catch (e) {
      await controller?.dispose();
      _camera = null;

      if (mounted) {
        setState(() {
          _cameraReady = false;
          _error = '$e';
          _status = 'LỖI CAMERA';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _startingCamera = false);
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_availableCameras.length < 2 || _startingCamera) return;
    await _stopCamera();
    _selectedCameraIndex =
        (_selectedCameraIndex + 1) % _availableCameras.length;
    await _startCamera();
  }

  int _rotationDegrees() {
    final controller = _camera;
    if (controller == null) return 0;

    const orientations = <DeviceOrientation, int>{
      DeviceOrientation.portraitUp: 0,
      DeviceOrientation.landscapeLeft: 90,
      DeviceOrientation.portraitDown: 180,
      DeviceOrientation.landscapeRight: 270,
    };

    final deviceRotation =
        orientations[controller.value.deviceOrientation] ?? 0;

    if (Platform.isIOS) return deviceRotation;

    if (_isFrontCamera) {
      return (controller.description.sensorOrientation + deviceRotation) % 360;
    }

    return (controller.description.sensorOrientation - deviceRotation + 360) %
        360;
  }

  void _onCameraFrame(CameraImage image) {
    if (_processing) return;

    final pipeline = _pipeline;
    if (pipeline == null || pipeline.isBusy || !mounted) return;

    FaceMeshFrame? frame;

    try {
      if (Platform.isAndroid) {
        final nv21 = _toNv21(image);
        if (nv21 != null) frame = nv21;
      } else if (Platform.isIOS) {
        frame = _toBgra(image);
      }

      if (frame == null) return;

      _processing = true;
      _runInference(
        pipeline,
        frame,
        _rotationDegrees(),
      );
    } catch (e) {
      _processing = false;
      debugPrint('Camera frame error: $e');
    }
  }

  Future<void> _runInference(
    FaceMeshIsolatePipeline pipeline,
    FaceMeshFrame frame,
    int rotation,
  ) async {
    try {
      final result = await pipeline.process(
        frame,
        rotationDegrees: rotation,
      );

      if (!mounted || !identical(pipeline, _pipeline)) return;

      final landmarks = result.meshResult?.landmarks;
      final count = landmarks?.length ?? 0;

      EyeTrackingResult? eyeResult;
      HeadPoseResult? headPose;
      FacialExpressionResult? expressionResult;
      GazeTrackingResult? gazeResult;

      if (landmarks != null && count >= 468) {
        final points = landmarks
            .map((landmark) => Offset(landmark.x, landmark.y))
            .toList(growable: false);

        eyeResult = _eyeTrackingService.analyze(points);
        headPose = _headPoseService.analyze(points);
        expressionResult = _expressionService.analyze(points);

        if (count >= 478) {
          gazeResult = _gazeTrackingService.analyze(points);
        }
      }

      final blinking = eyeResult?.isBlinking ?? false;
      final lastBlink = _lastBlinkAt;
      bool blinkedNow = false;

      if (blinking &&
          !_wasBlinking &&
          (lastBlink == null ||
              DateTime.now().difference(lastBlink).inMilliseconds >= 180)) {
        _blinkCount++;
        _lastBlinkAt = DateTime.now();
        blinkedNow = true;
      }

      _wasBlinking = blinking;

      _evaluateFaceAlignment(result.meshResult, headPose);

      // CHỈ quét biểu cảm & tính điểm nói dối khi đầu thẳng và nằm đúng khung hình!
      if (count >= 468 && _isFaceAligned) {
        _updateLiveLieTelemetry(
          eye: eyeResult,
          head: headPose,
          gaze: gazeResult,
          expr: expressionResult,
          blinkedNow: blinkedNow,
        );
      } else {
        expressionResult = null;
      }

      final now = DateTime.now();
      final previous = _lastFrameTime;
      if (previous != null) {
        final elapsed = now.difference(previous).inMilliseconds;
        if (elapsed > 0) {
          _fps = (1000 / elapsed).round();
        }
      }
      _lastFrameTime = now;

      setState(() {
        _inference = result;
        _landmarkCount = count;
        _eyeResult = _isFaceAligned ? eyeResult : null;
        _headPoseResult = headPose;
        _expressionResult = expressionResult;
        _gazeResult = _isFaceAligned ? gazeResult : null;
        _status = count < 468
            ? 'Đang tìm khuôn mặt...'
            : _isFaceAligned
                ? 'Đầu thẳng chuẩn · Đang quét biểu cảm'
                : 'Giữ đầu thẳng trong khung để bắt đầu quét';
      });
    } catch (e) {
      debugPrint('FaceMesh inference error: $e');
      if (mounted) {
        setState(() => _error = 'Inference error: $e');
      }
    } finally {
      _processing = false;
    }
  }

  FaceMeshNv21Image? _toNv21(CameraImage image) {
    final planes = image.planes;

    if (planes.isEmpty || image.width.isOdd || image.height.isOdd) {
      return null;
    }

    if (planes.length == 1) {
      final plane = planes.first;

      return FaceMeshNv21Image.tryFromSinglePlane(
        bytes: plane.bytes,
        width: image.width,
        height: image.height,
        bytesPerRow: plane.bytesPerRow,
      );
    }

    if (planes.length == 2) {
      return FaceMeshNv21Image.tryFromYAndInterleavedVuPlanes(
        width: image.width,
        height: image.height,
        yPlane: _imagePlane(planes[0]),
        vuPlane: _imagePlane(planes[1]),
      );
    }

    if (planes.length >= 3) {
      return FaceMeshNv21Image.tryFromYuv420Planes(
        width: image.width,
        height: image.height,
        yPlane: _imagePlane(planes[0]),
        uPlane: _imagePlane(planes[1]),
        vPlane: _imagePlane(planes[2]),
      );
    }

    return null;
  }

  FaceMeshImagePlane _imagePlane(Plane plane) {
    return FaceMeshImagePlane(
      bytes: plane.bytes,
      bytesPerRow: plane.bytesPerRow,
      bytesPerPixel: plane.bytesPerPixel,
    );
  }

  FaceMeshImage? _toBgra(CameraImage image) {
    if (image.planes.isEmpty) return null;

    final plane = image.planes.first;

    return FaceMeshImage(
      pixels: plane.bytes,
      width: image.width,
      height: image.height,
      bytesPerRow: plane.bytesPerRow,
      pixelFormat: FaceMeshPixelFormat.bgra,
    );
  }

  Future<void> _stopCamera() async {
    final controller = _camera;
    _camera = null;

    if (mounted) {
      setState(() {
        _cameraReady = false;
        _inference = null;
        _landmarkCount = 0;
        _eyeResult = null;
        _headPoseResult = null;
        _expressionResult = null;
        _gazeResult = null;
        _blinkCount = 0;
        _wasBlinking = false;
        _lastBlinkAt = null;
        _status = 'CAMERA ĐÃ DỪNG';
      });
    }

    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {}

      await controller.dispose();
    }
  }

  Future<void> _saveSnapshotToVault() async {
    if (_landmarkCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa phát hiện khuôn mặt để lưu snapshot.')),
      );
      return;
    }

    final data = <String, dynamic>{
      'timestamp': DateTime.now().toIso8601String(),
      'landmarks_count': _landmarkCount,
      'fps': _fps,
      'blink_count': _blinkCount,
      'camera_lens': _isFrontCamera ? 'front' : 'back',
      'eye_tracking': _eyeResult == null
          ? null
          : {
              'average_ear': _eyeResult!.averageEar,
              'left_ear': _eyeResult!.leftEar,
              'right_ear': _eyeResult!.rightEar,
              'is_blinking': _eyeResult!.isBlinking,
            },
      'head_pose': _headPoseResult == null
          ? null
          : {
              'yaw_index': _headPoseResult!.yawIndex,
              'pitch_index': _headPoseResult!.pitchIndex,
              'roll_degrees': _headPoseResult!.rollDegrees,
              'yaw_direction': _headPoseResult!.yawDirection,
              'pitch_direction': _headPoseResult!.pitchDirection,
            },
      'gaze_tracking': _gazeResult == null
          ? null
          : {
              'horizontal_ratio': _gazeResult!.horizontalRatio,
              'vertical_ratio': _gazeResult!.verticalRatio,
              'direction': _gazeResult!.direction,
            },
      'facial_expression': _expressionResult == null
          ? null
          : {
              'primary_expression': _expressionResult!.primaryExpression,
              'behavioral_summary': _expressionResult!.behavioralSummary,
              'mouth_aspect_ratio': _expressionResult!.mouthAspectRatio,
              'smile_ratio': _expressionResult!.smileRatio,
              'is_mouth_open': _expressionResult!.isMouthOpen,
              'is_smiling': _expressionResult!.isSmiling,
              'is_brow_furrowed': _expressionResult!.isBrowFurrowed,
              'is_brow_raised': _expressionResult!.isBrowRaised,
            },
    };

    try {
      final record = await EvidenceService.registerRecord(
        'Facial_Scan_Snapshot_${DateTime.now().millisecondsSinceEpoch}',
        data,
        kind: 'facial_scan_snapshot',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✓ Đã lưu snapshot vào Vault! SHA-256: ${record['sha256'].toString().substring(0, 16)}…',
          ),
          backgroundColor: const Color(0xFF135A46),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi khi lưu snapshot: $e')),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _stopCamera();
    } else if (state == AppLifecycleState.resumed) {
      _ensureKeepScreenOn();
      if (!_videoScanMode && !_cameraReady && !_initializing) {
        unawaited(_startCamera());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _waveTimer?.cancel();
    _interrogationTimer?.cancel();
    _videoFrameTimer?.cancel();
    _scanBeamCtrl.dispose();
    _videoCtrl?.dispose();
    _deviceChannel.invokeMethod('releaseVideoRetriever').catchError((_) {});

    final controller = _camera;
    _camera = null;

    if (controller != null) {
      if (controller.value.isStreamingImages) {
        controller.stopImageStream();
      }
      controller.dispose();
    }

    _pipeline?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final videoCtrl = _videoCtrl;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
      children: [
        // --- COMPACT HEADER (KHÔNG CHỮ KỸ THUẬT) ---
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _videoScanMode ? 'QUÉT KHUÔN MẶT TỪ VIDEO' : 'QUÉT KHUÔN MẶT TRỰC TIẾP',
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _status,
                    style: const TextStyle(
                      color: Color(0xFF35D6B0),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (!_videoScanMode && _availableCameras.length > 1)
              IconButton(
                onPressed: _switchCamera,
                tooltip: 'Đổi camera trước/sau',
                icon: const Icon(Icons.flip_camera_ios, color: Color(0xFF65D9E8)),
              ),
            if (_videoScanMode)
              IconButton(
                onPressed: () {
                  setState(() => _autoAlignVideo = !_autoAlignVideo);
                  if (!_autoAlignVideo) {
                    setState(() {
                      _videoAutoScale = 1.0;
                      _videoAutoTx = 0.0;
                      _videoAutoTy = 0.0;
                    });
                  }
                },
                tooltip: _autoAlignVideo ? 'Đang bật tự căn mặt' : 'Đang tắt tự căn mặt',
                icon: Icon(
                  Icons.center_focus_strong_rounded,
                  color: _autoAlignVideo ? const Color(0xFF35D6B0) : Colors.white54,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // --- HÀNG NÚT ĐIỀU KHIỂN ĐỂ LÊN CAO (MỞ RA THẤY NGAY KHÔNG CẦN VUỐT) ---
        if (_initializing)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          Row(
            children: [
              if (!_videoScanMode) ...[
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    onPressed: _startingCamera
                        ? null
                        : (_cameraReady ? _stopCamera : _startCamera),
                    style: FilledButton.styleFrom(
                      backgroundColor: _cameraReady
                          ? Colors.redAccent.withValues(alpha: 0.88)
                          : const Color(0xFF35D6B0),
                      foregroundColor: _cameraReady ? Colors.white : Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    icon: Icon(
                      _cameraReady ? Icons.stop_rounded : Icons.camera_alt_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _startingCamera
                          ? 'ĐANG MỞ...'
                          : _cameraReady
                              ? 'DỪNG QUÉT'
                              : 'BẮT ĐẦU QUÉT KHUÔN MẶT',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: _pickAndScanVideo,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF65D9E8),
                      side: const BorderSide(color: Color(0xFF65D9E8), width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    icon: const Icon(Icons.video_file_outlined, size: 17),
                    label: const Text(
                      'UPLOAD VIDEO',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: videoCtrl == null
                        ? null
                        : () {
                            setState(() {
                              if (videoCtrl.value.isPlaying) {
                                videoCtrl.pause();
                              } else {
                                videoCtrl.play();
                              }
                            });
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF35D6B0),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: Icon(
                      videoCtrl?.value.isPlaying == true ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 18,
                    ),
                    label: Text(
                      videoCtrl?.value.isPlaying == true ? 'TẠM DỪNG' : 'PHÁT TIẾP',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickAndScanVideo,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF65D9E8),
                      side: const BorderSide(color: Color(0xFF65D9E8)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.upload_file_rounded, size: 16),
                    label: const Text('VIDEO KHÁC', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5)),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  onPressed: _switchToLiveCamera,
                  tooltip: 'Quay lại Camera trực tiếp',
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFF282B2E)),
                  icon: const Icon(Icons.videocam_rounded, color: Colors.white, size: 19),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: (_interrogating || _waitingForAlignment)
                      ? _cancelInterrogation
                      : _startInterrogation,
                  style: FilledButton.styleFrom(
                    backgroundColor: (_interrogating || _waitingForAlignment)
                        ? const Color(0xFFFF4D6D)
                        : const Color(0xFFFFB703),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  icon: Icon(
                    (_interrogating || _waitingForAlignment)
                        ? Icons.cancel_outlined
                        : Icons.psychology_alt_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _waitingForAlignment
                        ? 'ĐƯA MẶT VÀO KHUNG...'
                        : _interrogating
                            ? 'HỦY (CÂU ${_currentQuestionStep + 1}/$_totalQuestionsPerSession · ${_interrogationSecondsLeft}s)'
                            : 'THẨM VẤN 5 CÂU · BẮT NÓI DỐI',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                onPressed: (_interrogating || _waitingForAlignment)
                    ? null
                    : _openEditQuestionsDialog,
                tooltip: 'Chỉnh sửa 5 câu hỏi thẩm vấn',
                style: IconButton.styleFrom(backgroundColor: const Color(0xFF282B2E)),
                icon: const Icon(Icons.edit_note_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                onPressed: _landmarkCount > 0 ? _saveSnapshotToVault : null,
                tooltip: 'Lưu kết quả vào Kho',
                style: IconButton.styleFrom(backgroundColor: const Color(0xFF282B2E)),
                icon: const Icon(Icons.shield_outlined, color: Color(0xFF65D9E8), size: 19),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),

        // --- KHUNG QUÉT CAMERA HOẶC VIDEO TỰ ĐỘNG CĂN CHỈNH MẶT ---
        AspectRatio(
          aspectRatio: 1 / 1.05,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _hudAccentColor.withValues(alpha: _interrogating ? 0.9 : 0.35),
                  width: _interrogating ? 2.4 : 1.2,
                ),
              ),
              child: (_videoScanMode && videoCtrl != null && videoCtrl.value.isInitialized) ||
                      (!_videoScanMode && camera != null && camera.value.isInitialized)
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_videoScanMode && videoCtrl != null && videoCtrl.value.isInitialized)
                          LayoutBuilder(
                            builder: (_, constraints) {
                              _lastViewportW = constraints.maxWidth;
                              _lastViewportH = constraints.maxHeight;
                              final vSize = videoCtrl.value.size;
                              final baseScale = (vSize.width > 0 && vSize.height > 0)
                                  ? math.min(
                                      constraints.maxWidth / vSize.width,
                                      constraints.maxHeight / vSize.height,
                                    )
                                  : 1.0;
                              final dispW = (vSize.width > 0 ? vSize.width * baseScale : constraints.maxWidth);
                              final dispH = (vSize.height > 0 ? vSize.height * baseScale : constraints.maxHeight);

                              return Center(
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.translationValues(_videoAutoTx, _videoAutoTy, 0)
                                    ..scaleByDouble(_videoAutoScale, _videoAutoScale, 1.0, 1.0),
                                  child: SizedBox(
                                    width: dispW,
                                    height: dispH,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        VideoPlayer(videoCtrl),
                                        if (_inference?.meshResult != null) ...[
                                          CustomPaint(
                                            painter: FaceMeshPainter.fromInference(
                                              _inference!,
                                              strokeColor: const Color(0xFF65D9E8).withValues(alpha: 0.42),
                                              refinedEyeColor: const Color(0xFF35D6B0),
                                              irisColor: Colors.white,
                                              strokeWidth: 0.65,
                                              drawDots: true,
                                              dotRadius: 1.0,
                                              irisDotRadius: 2.5,
                                              scaleWithFace: true,
                                              mirrorHorizontal: false,
                                            ),
                                          ),
                                          CustomPaint(
                                            painter: DetailedExpressionMeshPainter(
                                              result: _inference!.meshResult!,
                                              mirrorHorizontal: false,
                                              isSmiling: _expressionResult?.isSmiling ?? false,
                                              isForcedSmile: _expressionResult?.isForcedSmile ?? false,
                                              isLipPressed: _expressionResult?.isLipPressed ?? false,
                                              isAsymmetric: _expressionResult?.isAsymmetric ?? false,
                                              isMouthOpen: _expressionResult?.isMouthOpen ?? false,
                                              isBrowFurrowed: _expressionResult?.isBrowFurrowed ?? false,
                                              isBrowRaised: _expressionResult?.isBrowRaised ?? false,
                                              isBlinking: _eyeResult?.isBlinking ?? false,
                                              isGazeAway: _isGazeAwayLive,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          )
                        else if (camera != null) ...[
                          CameraPreview(camera),
                          // Chỉ vẽ lưới FACS biểu cảm khi đầu thẳng trong khung hình!
                          if (_inference?.meshResult != null && _isFaceAligned) ...[
                            CustomPaint(
                              painter: FaceMeshPainter.fromInference(
                                _inference!,
                                strokeColor: const Color(0xFF65D9E8).withValues(alpha: 0.42),
                                refinedEyeColor: const Color(0xFF35D6B0),
                                irisColor: Colors.white,
                                strokeWidth: 0.65,
                                drawDots: true,
                                dotRadius: 1.0,
                                irisDotRadius: 2.5,
                                scaleWithFace: true,
                                mirrorHorizontal: _isFrontCamera,
                              ),
                            ),
                            CustomPaint(
                              painter: DetailedExpressionMeshPainter(
                                result: _inference!.meshResult!,
                                mirrorHorizontal: _isFrontCamera,
                                isSmiling: _expressionResult?.isSmiling ?? false,
                                isForcedSmile: _expressionResult?.isForcedSmile ?? false,
                                isLipPressed: _expressionResult?.isLipPressed ?? false,
                                isAsymmetric: _expressionResult?.isAsymmetric ?? false,
                                isMouthOpen: _expressionResult?.isMouthOpen ?? false,
                                isBrowFurrowed: _expressionResult?.isBrowFurrowed ?? false,
                                isBrowRaised: _expressionResult?.isBrowRaised ?? false,
                                isBlinking: _eyeResult?.isBlinking ?? false,
                                isGazeAway: _isGazeAwayLive,
                              ),
                            ),
                          ],
                        ],
                        AnimatedBuilder(
                          animation: _scanBeamCtrl,
                          builder: (_, __) => SciFiScannerOverlay(
                            scanProgress: _scanBeamCtrl.value,
                            faceLocked: _isFaceAligned,
                            alertMode: !_isFaceAligned || _truthScore < 55,
                            interrogationActive: _interrogating,
                          ),
                        ),
                        CustomPaint(
                          painter: FaceAlignmentGuidePainter(
                            isAligned: _isFaceAligned,
                            isDrifted: _hasEverAligned && !_isFaceAligned,
                            lockProgress: _waitingForAlignment ? _alignLockProgress : 0.0,
                          ),
                        ),
                        if (_videoScanMode)
                          Positioned(
                            top: 10,
                            left: 10,
                            child: _infoChip(
                              _autoAlignVideo ? 'TỰ ĐỘNG CĂN MẶT: BẬT' : 'TỰ ĐỘNG CĂN MẶT: TẮT',
                              color: _autoAlignVideo ? const Color(0xFF135A46) : Colors.black87,
                            ),
                          ),
                        if (_interrogating)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: _infoChip(
                              'THẨM VẤN: ${_interrogationSecondsLeft}s',
                              color: const Color(0xFFFF4D6D),
                            ),
                          ),
                        if (_interrogating && _activeSessionQuestions.isNotEmpty)
                          Positioned(
                            top: 42,
                            left: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFFB703).withValues(alpha: 0.85),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '🎙️ CÂU HỎI ${_currentQuestionStep + 1}/${_activeSessionQuestions.length}',
                                        style: const TextStyle(
                                          color: Color(0xFFFFB703),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      InkWell(
                                        onTap: _advanceQuestion,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFB703).withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            _currentQuestionStep + 1 >= _activeSessionQuestions.length
                                                ? 'CHỐT KẾT QUẢ →'
                                                : 'CÂU TIẾP →',
                                            style: const TextStyle(
                                              color: Color(0xFFFFB703),
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _activeSessionQuestions[_currentQuestionStep],
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        // Stack cảnh báo lệch khung + biểu cảm gọn gàng KHÔNG ĐÈ NHAU
                        Positioned(
                          bottom: 10,
                          left: 10,
                          right: 10,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!_isFaceAligned || _waitingForAlignment)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: (_hasEverAligned && !_isFaceAligned
                                            ? const Color(0xFFFF4D6D)
                                            : const Color(0xFFFFB703))
                                        .withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        _hasEverAligned && !_isFaceAligned
                                            ? Icons.warning_amber_rounded
                                            : Icons.center_focus_strong_rounded,
                                        color: Colors.black,
                                        size: 15,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          _waitingForAlignment && _isFaceAligned
                                              ? 'Giữ yên đầu trong khung hình để bắt đầu...'
                                              : _alignmentHint,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Colors.black,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (_expressionResult != null)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.80),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _hudAccentColor.withValues(alpha: 0.55),
                                    ),
                                  ),
                                  child: Text(
                                    '${_expressionResult!.primaryExpression}  •  TRUNG THỰC ${_truthScore.round()}%',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _hudAccentColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.face_retouching_natural,
                            size: 80,
                            color: Color(0xFF394653),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _startingCamera ? 'Đang khởi động camera...' : 'Chạm BẮT ĐẦU QUÉT hoặc UPLOAD VIDEO',
                            style: const TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // --- SÓNG CĂNG THẲNG & NÓI DỐI ---
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0E1A24),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _hudAccentColor.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.monitor_heart_outlined, color: _hudAccentColor, size: 16),
                      const SizedBox(width: 6),
                      const Text(
                        'SÓNG CĂNG THẲNG & NÓI DỐI',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _hudAccentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _truthScore < 52
                          ? 'CẢNH BÁO NÓI DỐI · ${_truthScore.round()}%'
                          : _truthScore < 72
                              ? 'NGHI NGỜ · ${_truthScore.round()}%'
                              : 'TRUNG THỰC · ${_truthScore.round()}%',
                      style: TextStyle(
                        color: _hudAccentColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              PolygraphWaveWidget(
                samples: _polygraphSamples,
                lineColor: _hudAccentColor,
                height: 54,
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (_truthScore / 100.0).clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: Colors.white12,
                  valueColor: AlwaysStoppedAnimation<Color>(_hudAccentColor),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // --- PHÂN TÍCH VI BIỂU CẢM CHUYÊN SÂU ---
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1D21),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF313438)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.biotech_outlined, color: Color(0xFF65D9E8), size: 17),
                  SizedBox(width: 7),
                  Text(
                    'PHÂN TÍCH VI BIỂU CẢM CHUYÊN SÂU',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _facsBar('Căng cơ mày / Áp lực tâm lý', _au4Tension, const Color(0xFFFF4D6D)),
              _facsBar('Nhướn mày / Cảnh giác cao', _au12BrowRaise, const Color(0xFFFFB703)),
              _facsBar('Cử động khóe miệng / Mỉm cười', _au12Smile, const Color(0xFF35D6B0)),
              _facsBar('Độ ổn định ánh nhìn & tư thế đầu', _gazeStability, const Color(0xFF65D9E8)),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: const TextStyle(color: Colors.redAccent),
          ),
        ],
        const SizedBox(height: 12),
        _metric(
          'TRẠNG THÁI BIỂU CẢM CHÍNH',
          _expressionResult?.primaryExpression ?? '--',
          _expressionResult?.behavioralSummary ?? 'Đang chờ nhận diện cơ mặt',
        ),
        _metric(
          'CHUYỂN ĐỘNG MẮT',
          _eyeResult == null
              ? '--'
              : _eyeResult!.isBlinking
                  ? 'MẮT ĐANG NHẮM'
                  : 'MẮT ĐANG MỞ',
          'Số lần chớp mắt trong phiên: $_blinkCount',
        ),
        _metric(
          'TRẠNG THÁI MIỆNG & CƯỜI',
          _expressionResult == null
              ? '--'
              : _expressionResult!.isForcedSmile
                  ? 'CƯỜI GƯỢNG / CĂNG THẲNG'
                  : _expressionResult!.isLipPressed
                      ? 'MÍM CHẶT MÔI / KÌM NÉN'
                      : _expressionResult!.isSmiling
                          ? 'MỈM CƯỜI TỰ NHIÊN'
                          : _expressionResult!.isMouthOpen
                              ? 'ĐANG MỞ MIỆNG / NÓI'
                              : 'THẢ LỎNG / TRUNG TÍNH',
          'Theo dõi cơ môi và khóe miệng theo thời gian thực',
        ),
        _metric(
          'TƯ THẾ ĐẦU',
          _headPoseResult == null
              ? '--'
              : '${_headPoseResult!.yawDirection} · ${_headPoseResult!.pitchDirection}',
          _headPoseResult == null
              ? 'Đang chờ dữ liệu tư thế đầu'
              : 'Độ nghiêng đầu: ${_headPoseResult!.rollDegrees.toStringAsFixed(1)}°',
        ),
        _metric(
          'HƯỚNG ÁNH NHÌN',
          _gazeResult?.direction ?? '--',
          'Phát hiện chuyển động đảo mắt và hướng tập trung',
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _infoChip(String value, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color?.withValues(alpha: 0.88) ?? Colors.black87,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _facsBar(String label, double value, Color color) {
    final pct = (value.clamp(0.0, 1.0) * 100).round();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
              Text(
                '$pct%',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: Colors.white10,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String title, String value, String detail) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF17212B),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
