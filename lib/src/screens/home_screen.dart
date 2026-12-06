import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';

import '../app.dart';
import '../services/api_service.dart';
import '../services/evidence_service.dart';
import '../widgets/polygraph_widgets.dart';
import 'auth_screen.dart';
import 'face_mesh_scanner_panel.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  String _backend = 'Đang kiểm tra backend…';
  bool _backendOnline = false;

  // Selected media
  File? _selectedVideo;
  File? _selectedAudio;

  // Video player
  VideoPlayerController? _videoController;
  Map<String, dynamic>? _videoAnalysisResult;

  // Voice recording & analysis
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  int _recordDurationSeconds = 0;
  Timer? _recordTimer;
  Map<String, dynamic>? _audioAnalysisResult;
  String _voiceEngine = 'auto'; // 'auto' | 'gemini' | 'hume'

  // AI Chat
  bool _busy = false;
  final _question = TextEditingController();
  final List<Map<String, String>> _chat = [];
  String? _activeContextDescription;
  String? _activeContextData;

  // Vault integrity states
  final Map<String, String> _verificationStatus = {};

  @override
  void initState() {
    super.initState();
    _checkBackend();
  }

  @override
  void dispose() {
    _question.dispose();
    _recordTimer?.cancel();
    _audioRecorder.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _checkBackend() async {
    try {
      final result = await ApiService.health();
      if (mounted) {
        final geminiOk = result['gemini_configured'] == true;
        final humeOk = result['hume_configured'] == true;
        final model = result['gemini_model'] ?? 'gemini-2.0-flash';
        String engineInfo;
        if (geminiOk && humeOk) {
          engineInfo = 'Gemini ($model) + Hume AI';
        } else if (geminiOk) {
          engineInfo = 'Gemini ($model)';
        } else if (humeOk) {
          engineInfo = 'Hume AI';
        } else {
          engineInfo = 'Chưa cấu hình API Key';
        }

        setState(() {
          _backendOnline = true;
          _backend = 'BACKEND ONLINE · $engineInfo';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _backendOnline = false;
          _backend = 'BACKEND OFFLINE · Khởi chạy backend tại port 8000';
        });
      }
    }
  }

  // --- VIDEO HANDLING ---
  Future<void> _pickVideo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.video,
    );
    if (result?.files.single.path == null) return;

    final file = File(result!.files.single.path!);
    await _initVideoPlayer(file);

    setState(() {
      _selectedVideo = file;
      _videoAnalysisResult = null;
    });
  }

  Future<void> _initVideoPlayer(File file) async {
    await _videoController?.dispose();
    _videoController = VideoPlayerController.file(file)
      ..initialize().then((_) {
        if (mounted) setState(() {});
      });
  }

  Future<void> _analyzeVideo() async {
    if (_selectedVideo == null) {
      _snack('Vui lòng chọn video trước.');
      return;
    }
    setState(() => _busy = true);
    try {
      final data = await ApiService.analyzeVideo(_selectedVideo!);
      setState(() {
        _videoAnalysisResult = data;
        _activeContextDescription = 'Phân tích video: ${_selectedVideo!.uri.pathSegments.last}';
        _activeContextData = jsonEncode(data);
      });
      _snack('Đã phân tích hành vi trong video thành công!');
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveVideoEvidence() async {
    if (_selectedVideo == null) {
      _snack('Vui lòng chọn video trước.');
      return;
    }

    final originalName = _selectedVideo!.uri.pathSegments.last;
    final defaultName = originalName.contains('.')
        ? originalName.substring(0, originalName.lastIndexOf('.'))
        : originalName;
    final nameController = TextEditingController(text: defaultName);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: cyan, width: 0.8),
        ),
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: cyan),
            SizedBox(width: 10),
            Text(
              'LƯU VIDEO VÀO VAULT',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.1),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập tên nhận diện cho video trong Evidence Vault:',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              autofocus: true,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Tên video',
                hintText: 'VD: Lời khai nghi can 1, Phỏng vấn nhân sự A...',
                filled: true,
                fillColor: panel2,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('HỦY', style: TextStyle(color: muted)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('LƯU BẰNG CHỨNG'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final customName = nameController.text.trim().isEmpty ? defaultName : nameController.text.trim();

    try {
      final record = await EvidenceService.registerFile(
        _selectedVideo!,
        customName: customName,
        kind: 'video',
        extraMetadata: _videoAnalysisResult,
      );
      _snack('Đã lưu "$customName" vào Vault. SHA-256: ${record['sha256'].toString().substring(0, 16)}…');
    } catch (e) {
      _snack('Không thể lưu: $e');
    }
  }

  Future<void> _pickVideoFromVault({bool forInsights = false}) async {
    final list = await EvidenceService.list();
    final items = forInsights
        ? list
        : list.where((item) {
            final m = item as Map<String, dynamic>;
            final kind = m['kind']?.toString() ?? '';
            final name = m['original_name']?.toString().toLowerCase() ?? '';
            return kind == 'video' || name.endsWith('.mp4') || name.endsWith('.mov');
          }).toList();

    if (items.isEmpty) {
      _snack(forInsights
          ? 'Kho lưu trữ hiện đang trống. Hãy lưu hồ sơ thẩm vấn, ảnh quét hoặc chọn file từ máy.'
          : 'Chưa có file video nào trong Kho lưu trữ. Hãy bấm CHỌN TỪ MÁY.');
      return;
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(18),
        shrinkWrap: true,
        children: [
          Text(
            forInsights ? 'CHỌN HỒ SƠ / VIDEO TỪ KHO LƯU TRỮ' : 'CHỌN VIDEO TỪ KHO LƯU TRỮ',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: cyan),
          ),
          const SizedBox(height: 12),
          ...items.map((item) {
            final m = item as Map<String, dynamic>;
            final kind = m['kind']?.toString() ?? '';
            final name = m['original_name']?.toString() ?? 'Hồ sơ';
            final path = m['stored_path']?.toString() ?? '';
            final meta = m['metadata'] as Map<String, dynamic>? ?? m['data'] as Map<String, dynamic>?;
            final isVideo = kind == 'video' || name.toLowerCase().endsWith('.mp4') || name.toLowerCase().endsWith('.mov');
            final isAudio = kind == 'audio' || name.toLowerCase().endsWith('.mp3') || name.toLowerCase().endsWith('.m4a') || name.toLowerCase().endsWith('.wav');
            final isPolygraph = kind == 'polygraph_dossier';

            final icon = isPolygraph
                ? Icons.monitor_heart_outlined
                : isVideo
                    ? Icons.movie_outlined
                    : isAudio
                        ? Icons.graphic_eq_rounded
                        : Icons.face_retouching_natural_outlined;
            final typeLabel = isPolygraph
                ? 'Hồ sơ Thẩm vấn'
                : isVideo
                    ? 'Video'
                    : isAudio
                        ? 'Giọng nói'
                        : 'Quét khuôn mặt';
            final sha = m['sha256']?.toString() ?? '';
            final shaShort = sha.length > 12 ? '${sha.substring(0, 12)}…' : sha;

            return ListTile(
              leading: Icon(icon, color: cyan),
              title: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              subtitle: Text(
                '$typeLabel · SHA-256: $shaShort',
                style: TextStyle(fontSize: 10.5, color: (meta != null || !isVideo) ? Colors.greenAccent : muted),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                if (isVideo) {
                  final file = File(path);
                  if (await file.exists()) {
                    await _initVideoPlayer(file);
                    setState(() {
                      _selectedVideo = file;
                      _videoAnalysisResult = meta;
                      _activeContextDescription = 'Video: $name';
                      _activeContextData = meta != null ? jsonEncode(meta) : null;
                    });
                    _snack('Đã chọn video: $name');
                    if (forInsights && meta == null) {
                      _promptAnalyzeVideoForInsights();
                    }
                  } else {
                    _snack('File không tồn tại trên đường dẫn lưu trữ.');
                  }
                } else {
                  // Hồ sơ Thẩm vấn / Quét mặt / Giọng nói trong Kho lưu trữ
                  String contextJson;
                  if (meta != null) {
                    contextJson = jsonEncode(meta);
                  } else if (path.isNotEmpty && await File(path).exists() && path.endsWith('.json')) {
                    contextJson = await File(path).readAsString();
                  } else {
                    contextJson = jsonEncode(m);
                  }
                  setState(() {
                    _activeContextDescription = '$typeLabel: $name';
                    _activeContextData = contextJson;
                  });
                  _snack('Đã nạp $typeLabel "$name" vào Trợ lý AI!');
                }
              },
            );
          }),
        ],
      ),
    );
  }

  void _pickVideoForInsights() {
    showModalBottomSheet(
      context: context,
      backgroundColor: panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.video_library, color: cyan),
                  SizedBox(width: 10),
                  Text(
                    'CHỌN VIDEO ĐỂ PHÂN TÍCH HÀNH VI',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: cyan, letterSpacing: 1.1),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Để AI Profiler đưa ra phân tích sâu sắc và lập hồ sơ tâm lý, vui lòng chọn video nguồn:',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 16),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: cyan.withValues(alpha: 0.3)),
                ),
                tileColor: panel2,
                leading: const Icon(Icons.folder_shared_outlined, color: cyan),
                title: const Text('Chọn từ Evidence Vault', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Dùng video đã lưu trữ trong kho bằng chứng', style: TextStyle(fontSize: 11, color: muted)),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: muted),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickVideoFromVault(forInsights: true);
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Colors.white12),
                ),
                tileColor: panel2,
                leading: const Icon(Icons.file_upload_outlined, color: cyan),
                title: const Text('Chọn file từ thiết bị (MP4/MOV)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Duyệt file video trên bộ nhớ thiết bị', style: TextStyle(fontSize: 11, color: muted)),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: muted),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _pickVideo();
                  if (_selectedVideo != null) {
                    setState(() {
                      _activeContextDescription = 'Video: ${_selectedVideo!.uri.pathSegments.last}';
                    });
                    _promptAnalyzeVideoForInsights();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _promptAnalyzeVideoForInsights() {
    if (_videoAnalysisResult == null && _selectedVideo != null) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: cyan, width: 0.8),
          ),
          title: const Row(
            children: [
              Icon(Icons.auto_awesome, color: cyan),
              SizedBox(width: 8),
              Text('PHÂN TÍCH VIDEO VỚI AI', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            'Video "${_selectedVideo!.uri.pathSegments.last}" chưa được phân tích tín hiệu hành vi.\nBạn có muốn tiến hành trích xuất dữ liệu với Gemini AI ngay bây giờ?',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ĐỂ SAU', style: TextStyle(color: muted)),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _analyzeVideo();
              },
              icon: const Icon(Icons.auto_awesome, size: 16),
              label: const Text('PHÂN TÍCH NGAY'),
            ),
          ],
        ),
      );
    }
  }

  // --- AUDIO HANDLING & RECORDING ---
  Future<void> _pickAudio() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['wav', 'mp3', 'm4a', 'aac', 'ogg'],
    );
    if (result?.files.single.path == null) return;
    setState(() {
      _selectedAudio = File(result!.files.single.path!);
      _audioAnalysisResult = null;
    });
  }

  Future<void> _toggleAudioRecording() async {
    if (_isRecording) {
      // Stop recording
      _recordTimer?.cancel();
      try {
        final path = await _audioRecorder.stop();
        setState(() => _isRecording = false);
        if (path != null) {
          final file = File(path);
          setState(() {
            _selectedAudio = file;
            _audioAnalysisResult = null;
          });
          _snack('Đã ghi âm: ${file.uri.pathSegments.last} (${_recordDurationSeconds}s)');
        }
      } catch (e) {
        setState(() => _isRecording = false);
        _snack('Lỗi dừng ghi âm: $e');
      }
    } else {
      // Start recording
      final hasPermission = await _audioRecorder.hasPermission();
      if (!hasPermission) {
        _snack('Ứng dụng chưa được cấp quyền micro.');
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final path = '${tempDir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.m4a';

      try {
        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000, sampleRate: 44100),
          path: path,
        );
        setState(() {
          _isRecording = true;
          _recordDurationSeconds = 0;
        });
        _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (mounted) setState(() => _recordDurationSeconds++);
        });
      } catch (e) {
        _snack('Lỗi bắt đầu ghi âm: $e');
      }
    }
  }

  Future<void> _analyzeAudio() async {
    if (_selectedAudio == null) {
      _snack('Vui lòng chọn hoặc ghi âm file âm thanh.');
      return;
    }
    setState(() => _busy = true);
    try {
      final data = await ApiService.analyzeAudio(_selectedAudio!, engine: _voiceEngine);
      setState(() {
        _audioAnalysisResult = data;
        _activeContextDescription = 'Phân tích âm thanh: ${_selectedAudio!.uri.pathSegments.last}';
        _activeContextData = jsonEncode(data);
      });
      _snack('Đã hoàn tất phân tích đặc trưng giọng nói!');
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveAudioEvidence() async {
    if (_selectedAudio == null) {
      _snack('Chọn hoặc ghi âm trước khi lưu.');
      return;
    }

    final originalName = _selectedAudio!.uri.pathSegments.last;
    final defaultName = originalName.contains('.')
        ? originalName.substring(0, originalName.lastIndexOf('.'))
        : originalName;
    final nameController = TextEditingController(text: defaultName);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: cyan, width: 0.8),
        ),
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: cyan),
            SizedBox(width: 10),
            Text(
              'LƯU AUDIO VÀO VAULT',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.1),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập tên nhận diện cho file âm thanh:',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              autofocus: true,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Tên audio',
                hintText: 'VD: Cuộc gọi ghi âm 1...',
                filled: true,
                fillColor: panel2,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('HỦY', style: TextStyle(color: muted)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('LƯU BẰNG CHỨNG'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final customName = nameController.text.trim().isEmpty ? defaultName : nameController.text.trim();

    try {
      final record = await EvidenceService.registerFile(
        _selectedAudio!,
        customName: customName,
        kind: 'audio',
        extraMetadata: _audioAnalysisResult,
      );
      _snack('Đã lưu "$customName" vào Vault. SHA-256: ${record['sha256'].toString().substring(0, 16)}…');
    } catch (e) {
      _snack('Không thể lưu: $e');
    }
  }

  // --- AI CHAT & INSIGHTS ---
  Future<void> _ask([String? customPrompt]) async {
    final q = customPrompt ?? _question.text.trim();
    if (q.isEmpty) return;

    // Yêu cầu chọn video trước khi hỏi AI
    if (_selectedVideo == null && _activeContextData == null) {
      _snack('Vui lòng chọn video trước khi hỏi AI!');
      _pickVideoForInsights();
      return;
    }

    // Nếu đã chọn video nhưng chưa trích xuất tín hiệu, tự động phân tích video trước
    if (_videoAnalysisResult == null && _selectedVideo != null && _activeContextData == null) {
      _snack('Đang tự động phân tích video trước khi đối thoại cùng AI...');
      await _analyzeVideo();
      if (_videoAnalysisResult == null) {
        _snack('Không thể trích xuất dữ liệu từ video. Vui lòng thử lại.');
        return;
      }
    }

    if (customPrompt == null) _question.clear();
    setState(() {
      _chat.add({'role': 'user', 'text': q});
      _busy = true;
    });

    try {
      final answer = await ApiService.askGemini(
        q,
        reportJson: _activeContextData,
      );
      if (mounted) {
        setState(() => _chat.add({'role': 'ai', 'text': answer}));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _chat.add({'role': 'ai', 'text': 'Không thể gọi AI: $e'}));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _sendToInsights(String contextName, Map<String, dynamic> data, String initialQuestion) {
    setState(() {
      _activeContextDescription = contextName;
      _activeContextData = jsonEncode(data);
      _tab = 5; // Switch to AI tab
    });
    _ask(initialQuestion);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showFeedbackDialog() async {
    final user = ApiService.currentUser;
    final nameCtrl = TextEditingController(
      text: (user?['full_name']?.toString() == 'Khách Offline')
          ? ''
          : (user?['full_name']?.toString() ?? ''),
    );
    final contactCtrl = TextEditingController(
      text: (user?['source'] == 'offline_guest')
          ? ''
          : (user?['contact']?.toString() ?? ''),
    );
    final commentCtrl = TextEditingController();
    int rating = 5;
    String category = 'Tổng thể & Trải nghiệm';
    bool sending = false;
    String? errorMsg;

    const categories = [
      'Tổng thể & Trải nghiệm',
      'Quét khuôn mặt 478 điểm',
      'Phân tích Video / Giọng nói',
      'Trợ lý Tâm lý AI',
      'Giao diện & Tốc độ',
    ];

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: panel,
          title: const Row(
            children: [
              Icon(Icons.rate_review_outlined, color: cyan, size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gửi Ý Kiến Góp Ý Sản Phẩm',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Mỗi góp ý của bạn giúp Nhóm 05 cải thiện độ chính xác AI và trải nghiệm người dùng.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final star = i + 1;
                    return IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setDlg(() => rating = star),
                      icon: Icon(
                        star <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                        color: star <= rating ? const Color(0xFFFFC857) : muted,
                        size: 32,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  dropdownColor: panel2,
                  decoration: const InputDecoration(labelText: 'Mục góp ý'),
                  items: categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Họ tên của bạn',
                    hintText: 'Nguyễn Văn A',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contactCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Email hoặc SĐT',
                    hintText: '0912345678',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: commentCtrl,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Ý kiến đóng góp *',
                    hintText: 'Bạn thích điểm nào? Tính năng nào cần cải thiện thêm?',
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMsg!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx, false),
              child: const Text('Hủy', style: TextStyle(color: muted)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: cyan, foregroundColor: ink),
              onPressed: sending
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().length < 2) {
                        setDlg(() => errorMsg = 'Vui lòng nhập họ tên.');
                        return;
                      }
                      if (commentCtrl.text.trim().length < 5) {
                        setDlg(() => errorMsg = 'Vui lòng nhập góp ý tối thiểu 5 ký tự.');
                        return;
                      }
                      setDlg(() {
                        sending = true;
                        errorMsg = null;
                      });
                      try {
                        await ApiService.submitFeedback(
                          userName: nameCtrl.text,
                          contact: contactCtrl.text.trim().isEmpty ? 'N/A' : contactCtrl.text,
                          rating: rating,
                          category: category,
                          comment: commentCtrl.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setDlg(() {
                          sending = false;
                          errorMsg = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: ink),
                    )
                  : const Text('Gửi góp ý', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    contactCtrl.dispose();
    commentCtrl.dispose();

    if (submitted == true) {
      _snack('Cảm ơn bạn đã gửi góp ý! Dữ liệu đã được lưu về hệ thống Nhóm 05.');
    }
  }

  Future<void> _showAccountSheet() async {
    final user = ApiService.currentUser;
    final isCloud = ApiService.isCloudAccount;
    final urlCtrl = TextEditingController(text: ApiService.baseUrl);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: isCloud ? cyan.withValues(alpha: 0.18) : panel2,
                  child: Icon(
                    isCloud ? Icons.verified_user_rounded : Icons.person_outline,
                    color: isCloud ? cyan : muted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?['full_name']?.toString() ?? 'Chưa đăng nhập',
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        isCloud
                            ? '${user?['contact']} · Tài khoản Cloud'
                            : 'Đang dùng chế độ Offline (Chưa đồng bộ Cloud)',
                        style: TextStyle(fontSize: 12, color: isCloud ? cyan : Colors.orangeAccent),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(
                labelText: 'URL Máy chủ Backend (Cloud / Local)',
                hintText: 'https://nhom5-behavioral-ai-api.onrender.com',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      await ApiService.setCustomBaseUrl(urlCtrl.text);
                      await _checkBackend();
                      if (ctx.mounted) Navigator.pop(ctx);
                      _snack('Đã cập nhật máy chủ: ${ApiService.baseUrl}');
                    },
                    child: const Text('Lưu URL & Kiểm tra'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: cyan, foregroundColor: ink),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showFeedbackDialog();
                    },
                    icon: const Icon(Icons.rate_review_outlined, size: 18),
                    label: const Text('Gửi góp ý', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () async {
                await ApiService.logout();
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const AuthScreen()),
                );
              },
              icon: Icon(
                isCloud ? Icons.logout_rounded : Icons.login_rounded,
                color: isCloud ? Colors.redAccent : cyan,
                size: 18,
              ),
              label: Text(
                isCloud ? 'Đăng xuất / Đổi tài khoản' : 'Đăng ký / Đăng nhập tài khoản Cloud ngay',
                style: TextStyle(color: isCloud ? Colors.redAccent : cyan),
              ),
            ),
          ],
        ),
      ),
    );
    urlCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _dashboard(),
      _scanner(),
      _media(),
      _voice(),
      _vault(),
      _insights(),
    ];

    return Scaffold(
      backgroundColor: ink,
      appBar: _tab == 0
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF1D1F22),
              elevation: 0,
              centerTitle: true,
              leading: IconButton(
                icon: const Icon(Icons.notifications_none_rounded, color: Colors.white70, size: 22),
                tooltip: 'Trạng thái hệ thống',
                onPressed: _checkBackend,
              ),
              title: const Text(
                'PHÂN TÍCH HÀNH VI AI · NHÓM 05',
                style: TextStyle(
                  fontSize: 13.5,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.rate_review_outlined, color: cyan, size: 21),
                  tooltip: 'Gửi ý kiến góp ý',
                  onPressed: _showFeedbackDialog,
                ),
                IconButton(
                  icon: Icon(
                    Icons.face_retouching_natural_outlined,
                    color: _backendOnline ? Colors.white : Colors.orangeAccent,
                    size: 22,
                  ),
                  tooltip: 'Quét khuôn mặt trực tiếp',
                  onPressed: () => setState(() => _tab = 1),
                ),
              ],
            ),
      body: SafeArea(top: _tab != 0, child: pages[_tab]),
      bottomNavigationBar: _bmwBottomNav(),
    );
  }

  Widget _bmwBottomNav() {
    const items = <(IconData, String)>[
      (Icons.home_outlined, 'Trang chủ'),
      (Icons.face_retouching_natural_outlined, 'Quét mặt'),
      (Icons.videocam_outlined, 'Video'),
      (Icons.graphic_eq_rounded, 'Giọng nói'),
      (Icons.shield_outlined, 'Kho lưu'),
      (Icons.auto_awesome_outlined, 'Trợ lý AI'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF141618),
        border: Border(top: BorderSide(color: Color(0xFF282A2E), width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(items.length, (i) {
              final selected = _tab == i;
              return Expanded(
                child: InkWell(
                  onTap: () => setState(() => _tab = i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        items[i].$1,
                        size: 22,
                        color: selected ? Colors.white : const Color(0xFF7D828A),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        items[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? Colors.white : const Color(0xFF7D828A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 2.5,
                        width: selected ? 20 : 0,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // ================= TAB 0: TRANG CHỦ (PHONG CÁCH STUDIO TỐI GIẢN) =================
  Widget _dashboard() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final dateStr = '${now.day}/${now.month}/${now.year} $hh:$mm';

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.36, 0.56, 1.0],
          colors: [
            Color(0xFF565A5F),
            Color(0xFF33363A),
            Color(0xFF191B1D),
            Color(0xFF141618),
          ],
        ),
      ),
      child: ListView(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          left: 16,
          right: 16,
          bottom: 24,
        ),
        children: [
          // Thanh tiêu đề tối giản
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: _showAccountSheet,
                icon: const Icon(Icons.account_circle_outlined, color: Colors.white, size: 24),
                tooltip: 'Tài khoản & Cài đặt máy chủ',
              ),
              const Text(
                'Phân Tích Hành Vi · Nhóm 05',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
              IconButton(
                onPressed: _showFeedbackDialog,
                icon: const Icon(Icons.rate_review_outlined, color: cyan, size: 22),
                tooltip: 'Gửi ý kiến góp ý sản phẩm',
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Thẻ trạng thái + Tên tài khoản
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              InkWell(
                onTap: _checkBackend,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2F3236).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 7,
                        color: _backendOnline ? const Color(0xFF35D6B0) : Colors.orangeAccent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _backendOnline ? 'Trạng thái · Đang kết nối' : 'Trạng thái · Ngoại tuyến',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              InkWell(
                onTap: _showAccountSheet,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2F3236).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        ApiService.isCloudAccount ? Icons.verified_user_rounded : Icons.person_outline,
                        size: 13,
                        color: ApiService.isCloudAccount ? cyan : Colors.orangeAccent,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        ApiService.currentUser?['full_name']?.toString() ?? 'Tài khoản',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // CHỮ LỚN TIÊU ĐỀ + KHỐI KHUÔN MẶT AI 3D
          SizedBox(
            height: 225,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  top: 10,
                  child: Text(
                    _backendOnline ? 'SẴN\nSÀNG' : 'QUÉT\nMẶT AI',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 58,
                      height: 0.98,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.0,
                    ),
                  ),
                ),
                Positioned(
                  right: -6,
                  top: 12,
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = 1),
                    child: HeroAiFaceSculpture(
                      size: 215,
                      online: _backendOnline,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // Dòng cập nhật thời gian
          Text(
            'Cập nhật lúc $dateStr • ${_backendOnline ? "Hệ thống AI hoạt động tốt" : _backend}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFD0D4D9),
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 14),
          // Thanh trạng thái hệ thống AI
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF313438)),
            ),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: _backendOnline ? 1.0 : 0.65,
                    minHeight: 4.5,
                    backgroundColor: const Color(0xFF3B3F44),
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.radar_outlined, color: Colors.white70, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'Độ sẵn sàng máy quét',
                      style: TextStyle(color: Color(0xFFBFC4CA), fontSize: 13),
                    ),
                    const Spacer(),
                    Text(
                      _backendOnline ? '100' : '65',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      ' %  /  ',
                      style: TextStyle(color: Color(0xFFBFC4CA), fontSize: 13),
                    ),
                    const Text(
                      '478',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      ' điểm',
                      style: TextStyle(color: Color(0xFFBFC4CA), fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Thanh 5 nút truy cập nhanh
          Container(
            height: 60,
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF313438)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _quickActionIcon(Icons.face_retouching_natural_outlined, 'Quét khuôn mặt', () => setState(() => _tab = 1)),
                _quickActionIcon(Icons.psychology_alt_outlined, 'Thẩm vấn 10 giây', () => setState(() => _tab = 1)),
                _quickActionIcon(Icons.videocam_outlined, 'Phân tích Video', () => setState(() => _tab = 2)),
                _quickActionIcon(Icons.mic_none_rounded, 'Phân tích Giọng nói', () => setState(() => _tab = 3)),
                _quickActionIcon(Icons.shield_outlined, 'Kho chứng cứ', () => setState(() => _tab = 4)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Lưới 2 cột tính năng chính
          Row(
            children: [
              Expanded(
                child: _bmwFeatureCard(
                  icon: Icons.monitor_heart_outlined,
                  title: 'Phát Hiện Nói Dối',
                  subtitle: 'Quét khuôn mặt trực tiếp & Thẩm vấn 5 câu',
                  onTap: () => setState(() => _tab = 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _bmwFeatureCard(
                  icon: Icons.auto_awesome_outlined,
                  title: 'Trợ Lý Tâm Lý AI',
                  subtitle: 'Hỏi đáp giải mã hành vi & dấu hiệu nói dối',
                  onTap: () => setState(() => _tab = 5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _bmwFeatureCard(
                  icon: Icons.videocam_outlined,
                  title: 'Phân Tích Video',
                  subtitle: 'Đọc cử chỉ, ánh nhìn & biểu đồ Radar 5 trục',
                  onTap: () => setState(() => _tab = 2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _bmwFeatureCard(
                  icon: Icons.shield_outlined,
                  title: 'Kho Chứng Cứ',
                  subtitle: 'Lưu trữ hồ sơ thẩm vấn & đối chiếu SHA-256',
                  onTap: () => setState(() => _tab = 4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _showFeedbackDialog,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cyan.withValues(alpha: 0.35)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.rate_review_outlined, color: cyan, size: 22),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gửi Ý Kiến Góp Ý & Đánh Giá Sản Phẩm',
                          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Đóng góp nhận xét trải nghiệm trực tiếp cho Nhóm 05',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, color: cyan, size: 15),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionIcon(IconData icon, String tooltip, VoidCallback onTap) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, color: Colors.white, size: 24),
    );
  }

  Widget _bmwFeatureCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 132,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF313438)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF9EA4AC),
                fontSize: 11.5,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= TAB 1: SCANNER =================
  Widget _scanner() => const FaceMeshScannerPanel();

  // ================= TAB 2: VIDEO ANALYSIS =================
  Widget _media() => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _heading(
            'PHÂN TÍCH VIDEO HÀNH VI',
            'Tải video, xem phát trực tiếp và phân tích hành vi đa phương thức',
          ),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _pickVideo,
                  icon: const Icon(Icons.video_file_outlined),
                  label: const Text('CHỌN TỪ MÁY'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickVideoFromVault,
                  icon: const Icon(Icons.folder_shared_outlined),
                  label: const Text('CHỌN TỪ VAULT'),
                ),
              ),
              if (_selectedVideo != null) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _saveVideoEvidence,
                  tooltip: 'Lưu vào Vault',
                  icon: const Icon(Icons.shield_outlined, color: cyan),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (_selectedVideo != null) ...[
            _fileCard(_selectedVideo!),
            const SizedBox(height: 12),
            if (_videoController != null && _videoController!.value.isInitialized) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: _videoController!.value.aspectRatio,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      VideoPlayer(_videoController!),
                      VideoProgressIndicator(
                        _videoController!,
                        allowScrubbing: true,
                        colors: const VideoProgressColors(
                          playedColor: cyan,
                          bufferedColor: Colors.white24,
                          backgroundColor: Colors.black45,
                        ),
                      ),
                      Center(
                        child: IconButton(
                          iconSize: 48,
                          color: Colors.white.withValues(alpha: 0.8),
                          icon: Icon(
                            _videoController!.value.isPlaying
                                ? Icons.pause_circle_filled
                                : Icons.play_circle_filled,
                          ),
                          onPressed: () {
                            setState(() {
                              _videoController!.value.isPlaying
                                  ? _videoController!.pause()
                                  : _videoController!.play();
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton.icon(
              onPressed: _busy ? null : _analyzeVideo,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(_busy ? 'Đang phân tích video…' : 'Phân tích video với Gemini AI'),
            ),
          ],
          if (_videoAnalysisResult != null) ...[
            const SizedBox(height: 16),
            _videoResultCard(_videoAnalysisResult!),
          ],
        ],
      );

  Widget _videoResultCard(Map<String, dynamic> data) {
    final summary = data['summary']?.toString() ?? 'Không có tóm tắt';
    final confScore = data['confidence_score'];
    final credScore = data['credibility_score'];
    final profilerVerdict = data['profiler_verdict']?.toString();
    final eye = data['eye_contact'] as Map<String, dynamic>?;
    final head = data['head_and_posture'] as Map<String, dynamic>?;
    final face = data['facial_expressiveness'] as Map<String, dynamic>?;
    final speech = data['speech_and_delivery'] as Map<String, dynamic>?;
    final timeline = data['timeline_observations'] as List<dynamic>? ?? [];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.analytics, color: cyan, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'KẾT QUẢ PHÂN TÍCH VIDEO',
                  style: TextStyle(
                    color: cyan,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                if (confScore != null)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: cyan.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: cyan.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'TỰ TIN $confScore%',
                      style: const TextStyle(fontSize: 10, color: cyan, fontWeight: FontWeight.bold),
                    ),
                  ),
                if (credScore != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.greenAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'CHÂN THỰC $credScore%',
                      style: const TextStyle(fontSize: 10, color: Colors.greenAccent, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            // --- FBI DOSSIER VERDICT + 5-AXIS RADAR CHART ---
            Builder(
              builder: (_) {
                final truthPct = (credScore is num ? credScore.toDouble() : 82.0).clamp(15.0, 98.0);
                final confPct = (confScore is num ? confScore.toDouble() : 78.0).clamp(15.0, 98.0);
                final isDeceptive = truthPct < 62;
                final accent = isDeceptive ? const Color(0xFFFF4D6D) : const Color(0xFF35D6B0);
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A141D),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    children: [
                      VerdictStampBadge(
                        isDeceptive: isDeceptive,
                        truthScore: truthPct.round(),
                      ),
                      const SizedBox(height: 12),
                      BehavioralRadarChart(
                        accentColor: accent,
                        size: 215,
                        metrics: {
                          'Trung thực': truthPct / 100.0,
                          'Tự tin': confPct / 100.0,
                          'Bình tĩnh': ((truthPct * 0.6 + confPct * 0.4) / 100.0).clamp(0.2, 0.96),
                          'Tập trung': ((confPct * 0.7 + 22) / 100.0).clamp(0.25, 0.95),
                          'Kiên định': ((truthPct * 0.5 + confPct * 0.5) / 100.0).clamp(0.2, 0.96),
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              summary,
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
            if (profilerVerdict != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cyan.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cyan.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.psychology, color: cyan, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'KẾT LUẬN HỒ SƠ TÂM LÝ & HÀNH VI',
                          style: TextStyle(fontSize: 11, color: cyan, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      profilerVerdict,
                      style: const TextStyle(fontSize: 12, height: 1.45, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 24),
            if (eye != null)
              _subMetric('ÁNH NHÌN & TIẾP XÚC MẮT', eye['status'], eye['details']),
            if (head != null)
              _subMetric('TƯ THẾ & CỬ ĐỘNG ĐẦU', head['status'], head['details']),
            if (face != null)
              _subMetric('BIỂU CẢM KHUÔN MẶT', face['status'], face['details']),
            if (speech != null)
              _subMetric('NHỊP ĐIỆU & LỜI NÓI', speech['status'], speech['details']),
            if (timeline.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'DÒNG SỰ KIỆN QUAN SÁT (TIMELINE)',
                style: TextStyle(
                  fontSize: 11,
                  color: cyan,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 6),
              ...timeline.map((item) {
                final m = item as Map<String, dynamic>;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: panel2,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          m['timestamp']?.toString() ?? '',
                          style: const TextStyle(fontSize: 10, color: cyan),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          m['observation']?.toString() ?? '',
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _sendToInsights(
                      'Video Report',
                      data,
                      'Hãy tóm tắt và đánh giá các điểm nổi bật nhất trong bản phân tích video này.',
                    ),
                    icon: const Icon(Icons.chat, size: 16),
                    label: const Text('HỎI AI VỀ VIDEO NÀY'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ================= TAB 3: VOICE ANALYSIS =================
  Widget _voice() => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _heading(
            'PHÂN TÍCH GIỌNG NÓI & NGỮ ĐIỆU',
            'Đo lường đặc tính âm thanh, ngữ điệu và sắc thái biểu cảm giọng nói',
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pickAudio,
                  icon: const Icon(Icons.file_upload_outlined),
                  label: const Text('CHỌN FILE AUDIO'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _toggleAudioRecording,
                  style: FilledButton.styleFrom(
                    backgroundColor: _isRecording ? Colors.redAccent : cyan.withValues(alpha: 0.2),
                    foregroundColor: _isRecording ? Colors.white : cyan,
                  ),
                  icon: Icon(_isRecording ? Icons.stop : Icons.mic),
                  label: Text(
                    _isRecording ? 'DỪNG (${_recordDurationSeconds}s)' : 'GHI ÂM TRỰC TIẾP',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_selectedAudio != null) ...[
            _fileCard(_selectedAudio!),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Engine: ', style: TextStyle(color: muted, fontSize: 12)),
                const SizedBox(width: 6),
                DropdownButton<String>(
                  value: _voiceEngine,
                  dropdownColor: panel2,
                  underline: const SizedBox(),
                  style: const TextStyle(color: cyan, fontSize: 12, fontWeight: FontWeight.bold),
                  items: const [
                    DropdownMenuItem(value: 'auto', child: Text('Tự động (Auto)')),
                    DropdownMenuItem(value: 'gemini', child: Text('Gemini Multimodal')),
                    DropdownMenuItem(value: 'hume', child: Text('Hume AI')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _voiceEngine = val);
                  },
                ),
                const Spacer(),
                IconButton.filledTonal(
                  onPressed: _saveAudioEvidence,
                  tooltip: 'Lưu vào Vault',
                  icon: const Icon(Icons.shield_outlined, color: cyan),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _analyzeAudio,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.graphic_eq),
              label: Text(_busy ? 'Đang phân tích âm thanh…' : 'Phân tích đặc tính giọng nói'),
            ),
          ],
          if (_audioAnalysisResult != null) ...[
            const SizedBox(height: 16),
            _audioResultCard(_audioAnalysisResult!),
          ],
        ],
      );

  Widget _audioResultCard(Map<String, dynamic> data) {
    final engine = data['engine']?.toString() ?? 'Audio Engine';
    final emotions = data['primary_emotions'] as List<dynamic>? ?? [];
    final speech = data['speech_metrics'] as Map<String, dynamic>?;
    final observations = data['behavioral_observations'] as List<dynamic>? ?? [];
    final summary = data['summary']?.toString();
    final profilerVerdict = (data['profiler_verdict'] ?? data['vocal_profile_verdict'])?.toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.graphic_eq, color: cyan, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'BÁO CÁO PHÂN TÍCH GIỌNG NÓI',
                      style: TextStyle(
                        color: cyan,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
                Text(
                  engine.toUpperCase(),
                  style: const TextStyle(fontSize: 10, color: muted),
                ),
              ],
            ),
            if (summary != null) ...[
              const SizedBox(height: 10),
              Text(summary, style: const TextStyle(fontSize: 13, height: 1.5)),
            ],
            if (emotions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Center(
                child: BehavioralRadarChart(
                  accentColor: cyan,
                  size: 205,
                  metrics: {
                    'Trung thực': 0.84,
                    'Ổn định giọng': 0.79,
                    'Tự tin': 0.86,
                    'Kiểm soát': 0.81,
                    'Năng lượng': ((emotions.first is Map && emotions.first['score'] is num)
                            ? (emotions.first['score'] as num).toDouble()
                            : 0.78)
                        .clamp(0.35, 0.96),
                  },
                ),
              ),
            ],
            if (profilerVerdict != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cyan.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cyan.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.psychology, color: cyan, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'KẾT LUẬN NGỮ ĐIỆU & PHONG THÁI',
                          style: TextStyle(fontSize: 11, color: cyan, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      profilerVerdict,
                      style: const TextStyle(fontSize: 12, height: 1.45, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 24),
            if (emotions.isNotEmpty) ...[
              const Text(
                'ƯỚC TÍNH SẮC THÁI CẢM XÚC (PROSODY EMOTIONS)',
                style: TextStyle(
                  fontSize: 11,
                  color: cyan,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              ...emotions.map((item) {
                final m = item as Map<String, dynamic>;
                final name = m['name']?.toString() ?? 'Emotion';
                final score = (m['score'] as num?)?.toDouble() ?? 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(name, style: const TextStyle(fontSize: 12)),
                          Text(
                            '${score.toStringAsFixed(0)}%',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: cyan),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: (score / 100).clamp(0.0, 1.0),
                        backgroundColor: panel2,
                        color: cyan,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (speech != null) ...[
              const SizedBox(height: 14),
              const Text(
                'CHỈ SỐ ĐẶC TRƯNG ÂM HỌC',
                style: TextStyle(
                  fontSize: 11,
                  color: cyan,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              ...speech.entries.map((e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(e.key.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(fontSize: 11, color: muted)),
                        Text(e.value.toString(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )),
            ],
            if (observations.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'QUAN SÁT HÀNH VI TỪ GIỌNG NÓI',
                style: TextStyle(
                  fontSize: 11,
                  color: cyan,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 6),
              ...observations.map((obs) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• ', style: TextStyle(color: cyan)),
                        Expanded(
                          child: Text(
                            obs.toString(),
                            style: const TextStyle(fontSize: 12, color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  )),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _sendToInsights(
                      'Voice Report',
                      data,
                      'Hãy phân tích sâu sắc các đặc trưng giọng nói, sự tự tin và năng lượng giao tiếp trong bản ghi này.',
                    ),
                    icon: const Icon(Icons.chat, size: 16),
                    label: const Text('HỎI AI VỀ DỮ LIỆU NÀY'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ================= TAB 4: EVIDENCE VAULT =================
  Widget _vault() => FutureBuilder<List<dynamic>>(
        future: EvidenceService.list(),
        builder: (context, snapshot) {
          final rows = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _heading(
                'KHO LƯU TRỮ CHỨNG CỨ',
                'Quản lý dữ liệu chứng cứ, niêm phong mã băm SHA-256 toàn vẹn',
              ),
              if (!snapshot.hasData)
                const Center(child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                )),
              if (rows.isEmpty && snapshot.hasData)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Text(
                      'Chưa có bản ghi nào trong Evidence Vault.\nCác file hoặc snapshot khi lưu sẽ được niêm phong tại đây.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, height: 1.5),
                    ),
                  ),
                ),
              ...rows.reversed.map((r) {
                final map = r as Map<String, dynamic>;
                final sha = map['sha256']?.toString() ?? '';
                final path = map['stored_path']?.toString() ?? '';
                final isVerified = _verificationStatus[sha];

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              map['kind'] == 'video'
                                  ? Icons.movie_outlined
                                  : (map['kind'] == 'audio'
                                      ? Icons.audiotrack
                                      : Icons.shield_outlined),
                              color: cyan,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                map['original_name']?.toString() ?? 'Evidence Media',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: panel2,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                (map['kind']?.toString() ?? 'MEDIA').toUpperCase(),
                                style: const TextStyle(fontSize: 10, color: cyan, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'SHA-256: $sha',
                          style: const TextStyle(fontSize: 10, color: muted, fontFamily: 'monospace'),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Thời gian: ${map['created_at_utc'] ?? '—'}',
                          style: const TextStyle(fontSize: 10, color: muted),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (isVerified == 'verified')
                              const Row(
                                children: [
                                  Icon(Icons.check_circle, color: Colors.greenAccent, size: 16),
                                  SizedBox(width: 4),
                                  Text('TOÀN VẸN (KHỚP HASH)', style: TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                                ],
                              )
                            else if (isVerified == 'tampered')
                              const Row(
                                children: [
                                  Icon(Icons.error, color: Colors.redAccent, size: 16),
                                  SizedBox(width: 4),
                                  Text('SAI LỆCH HASH (BỊ SỬA)', style: TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                                ],
                              )
                            else if (isVerified == 'missing')
                              const Row(
                                children: [
                                  Icon(Icons.warning, color: Colors.orangeAccent, size: 16),
                                  SizedBox(width: 4),
                                  Text('FILE ĐÃ BỊ XÓA', style: TextStyle(color: Colors.orangeAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                                ],
                              )
                            else
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final status = await EvidenceService.verifyIntegrity(path, sha);
                                  setState(() => _verificationStatus[sha] = status);
                                },
                                icon: const Icon(Icons.verified, size: 14),
                                label: const Text('KIỂM TRA TÍNH TOÀN VẸN', style: TextStyle(fontSize: 11)),
                              ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                              tooltip: 'Xóa bản ghi',
                              onPressed: () async {
                                final deleted = await EvidenceService.delete(sha);
                                if (deleted) {
                                  setState(() {});
                                  _snack('Đã xóa bản ghi khỏi Vault.');
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () {
                                  final dataMap = map['data'] ?? map['metadata'] ?? map;
                                  _sendToInsights(
                                    map['original_name']?.toString() ?? 'Vault Evidence',
                                    dataMap is Map<String, dynamic> ? dataMap : {'record': dataMap.toString()},
                                    'Hãy phân tích và tóm tắt chi tiết các chỉ số hành vi, biểu cảm trong bản ghi này.',
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: cyan.withValues(alpha: 0.15),
                                  foregroundColor: cyan,
                                ),
                                icon: const Icon(Icons.auto_awesome, size: 14),
                                label: const Text('PHÂN TÍCH VỚI AI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            if (map['kind'] == 'video' || (map['original_name']?.toString().toLowerCase().endsWith('.mp4') ?? false) || (map['original_name']?.toString().toLowerCase().endsWith('.mov') ?? false)) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final path = map['stored_path']?.toString();
                                    if (path != null) {
                                      final file = File(path);
                                      if (await file.exists()) {
                                        await _initVideoPlayer(file);
                                        setState(() {
                                          _selectedVideo = file;
                                          _tab = 2; // Switch to Video tab
                                        });
                                      } else {
                                        _snack('Không tìm thấy file video trên đĩa.');
                                      }
                                    }
                                  },
                                  icon: const Icon(Icons.play_arrow, size: 15),
                                  label: const Text('MỞ VIDEO', style: TextStyle(fontSize: 11)),
                                ),
                              ),
                            ],
                            if (map['kind'] == 'audio' || (map['original_name']?.toString().toLowerCase().endsWith('.m4a') ?? false) || (map['original_name']?.toString().toLowerCase().endsWith('.wav') ?? false)) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final path = map['stored_path']?.toString();
                                    if (path != null) {
                                      final file = File(path);
                                      if (await file.exists()) {
                                        setState(() {
                                          _selectedAudio = file;
                                          _tab = 3; // Switch to Voice tab
                                        });
                                      } else {
                                        _snack('Không tìm thấy file âm thanh trên đĩa.');
                                      }
                                    }
                                  },
                                  icon: const Icon(Icons.graphic_eq, size: 15),
                                  label: const Text('MỞ AUDIO', style: TextStyle(fontSize: 11)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      );

  // ================= TAB 5: AI INSIGHTS =================
  Widget _insights() => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _heading(
            'TRỢ LÝ AI PHÂN TÍCH TÂM LÝ',
            'Chuyên gia Profiler AI phân tích sâu sắc tác phong, vi biểu cảm và độ tự tin',
          ),
          _videoSelectionCardForInsights(),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _suggestionChip('Đánh giá mức độ tự tin'),
              _suggestionChip('Phân tích vi biểu cảm & ánh nhìn'),
              _suggestionChip('Lập hồ sơ tâm lý & tác phong'),
              _suggestionChip('Đo lường tính chân thực'),
              _suggestionChip('Điểm mạnh & điểm yếu giao tiếp'),
            ],
          ),
          const SizedBox(height: 14),
          if (_chat.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Center(
                child: Text(
                  'Chọn video và đặt câu hỏi để AI Profiler lập hồ sơ hành vi, phân tích mức độ tự tin, tính chân thực và các tín hiệu vi biểu cảm sâu sắc.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, height: 1.5),
                ),
              ),
            ),
          ..._chat.map(
            (m) => Align(
              alignment: m['role'] == 'user' ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 5),
                padding: const EdgeInsets.all(14),
                constraints: const BoxConstraints(maxWidth: 320),
                decoration: BoxDecoration(
                  color: m['role'] == 'user' ? const Color(0xFF17313B) : panel,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: m['role'] == 'user'
                        ? cyan.withValues(alpha: 0.3)
                        : Colors.white.withValues(alpha: 0.05),
                  ),
                ),
                child: Text(
                  m['text'] ?? '',
                  style: const TextStyle(height: 1.45, fontSize: 13),
                ),
              ),
            ),
          ),
          if (_busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(color: cyan, backgroundColor: panel2),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _question,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Hỏi AI Profiler về hành vi, vi biểu cảm, độ tự tin…',
              suffixIcon: IconButton(
                onPressed: _busy ? null : () => _ask(),
                icon: const Icon(Icons.send, color: cyan),
              ),
            ),
            onSubmitted: (val) {
              if (!_busy) _ask();
            },
          ),
        ],
      );

  Widget _videoSelectionCardForInsights() {
    final hasVideo = _selectedVideo != null || _activeContextDescription != null;
    final isAnalyzed = _videoAnalysisResult != null || (_activeContextData != null && _activeContextData!.contains('summary'));

    if (!hasVideo) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: panel2,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cyan.withValues(alpha: 0.4), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.video_library_outlined, color: cyan, size: 20),
                SizedBox(width: 8),
                Text(
                  'BẮT BUỘC: CHỌN VIDEO ĐỂ PHÂN TÍCH',
                  style: TextStyle(
                    color: cyan,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Để AI Profiler đưa ra nhận định hành vi, vi biểu cảm và lập hồ sơ tâm lý chính xác, vui lòng chọn video trước:',
              style: TextStyle(fontSize: 12, color: muted, height: 1.4),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _pickVideoFromVault(forInsights: true),
                    icon: const Icon(Icons.folder_shared_outlined, size: 16),
                    label: const Text('CHỌN TỪ VAULT', style: TextStyle(fontSize: 11)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await _pickVideo();
                      if (_selectedVideo != null) {
                        setState(() {
                          _activeContextDescription = 'Video: ${_selectedVideo!.uri.pathSegments.last}';
                        });
                        _promptAnalyzeVideoForInsights();
                      }
                    },
                    icon: const Icon(Icons.file_upload_outlined, size: 16),
                    label: const Text('CHỌN TỪ MÁY', style: TextStyle(fontSize: 11)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final videoName = _activeContextDescription ?? _selectedVideo?.uri.pathSegments.last ?? 'Video';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isAnalyzed ? cyan.withValues(alpha: 0.08) : panel2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAnalyzed ? cyan.withValues(alpha: 0.5) : Colors.orangeAccent.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isAnalyzed ? Icons.check_circle : Icons.warning_amber,
                color: isAnalyzed ? Colors.greenAccent : Colors.orangeAccent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  videoName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.change_circle_outlined, color: cyan, size: 20),
                tooltip: 'Đổi video khác',
                onPressed: _pickVideoForInsights,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isAnalyzed ? Colors.greenAccent.withValues(alpha: 0.15) : Colors.orangeAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isAnalyzed ? 'ĐÃ TRÍCH XUẤT TÍN HIỆU · SẴN SÀNG PHÂN TÍCH' : 'CHƯA TRÍCH XUẤT DỮ LIỆU TỪ VIDEO',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isAnalyzed ? Colors.greenAccent : Colors.orangeAccent,
                  ),
                ),
              ),
              const Spacer(),
              if (!isAnalyzed)
                FilledButton.tonalIcon(
                  onPressed: _busy ? null : _analyzeVideo,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.auto_awesome, size: 14),
                  label: const Text('PHÂN TÍCH VIDEO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _suggestionChip(String label) => ActionChip(
        label: Text(label, style: const TextStyle(fontSize: 11)),
        backgroundColor: panel2,
        side: BorderSide(color: cyan.withValues(alpha: 0.2)),
        onPressed: _busy ? null : () => _ask(label),
      );

  // ================= UI HELPERS =================
  Widget _heading(String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: muted, fontSize: 12)),
          ],
        ),
      );

  Widget _fileCard(File file) => Card(
        child: ListTile(
          leading: const Icon(Icons.attach_file, color: cyan),
          title: Text(
            file.uri.pathSegments.last,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            '${(file.lengthSync() / (1024 * 1024)).toStringAsFixed(2)} MB · ${file.path}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: muted),
          ),
        ),
      );

  Widget _subMetric(String title, dynamic status, dynamic details) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: muted,
                  ),
                ),
                Text(
                  status?.toString() ?? '',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: cyan,
                  ),
                ),
              ],
            ),
            if (details != null) ...[
              const SizedBox(height: 3),
              Text(
                details.toString(),
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ],
        ),
      );
}
