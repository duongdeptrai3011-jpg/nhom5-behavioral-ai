import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'home_screen.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback? onAuthenticated;
  final bool allowBack;

  const AuthScreen({
    super.key,
    this.onAuthenticated,
    this.allowBack = false,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const _ink = Color(0xFF141618);
  static const _panel = Color(0xFF222427);
  static const _panel2 = Color(0xFF2B2E32);
  static const _cyan = Color(0xFF35D6B0);
  static const _muted = Color(0xFF9EA4AC);

  bool _isRegister = true;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _finishAuth() {
    if (!mounted) return;
    if (widget.onAuthenticated != null) {
      widget.onAuthenticated!();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final name = _nameCtrl.text.trim();
    final contact = _contactCtrl.text.trim();
    final pass = _passCtrl.text;

    if (_isRegister && name.length < 2) {
      setState(() => _error = 'Vui lòng nhập họ và tên (tối thiểu 2 ký tự).');
      return;
    }
    if (contact.length < 3) {
      setState(() => _error = 'Vui lòng nhập Email hoặc Số điện thoại hợp lệ.');
      return;
    }
    if (pass.length < 4) {
      setState(() => _error = 'Mật khẩu tối thiểu 4 ký tự.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_isRegister) {
        await ApiService.registerUser(
          fullName: name,
          contact: contact,
          password: pass,
        );
      } else {
        await ApiService.loginUser(
          contact: contact,
          password: pass,
        );
      }
      _finishAuth();
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _error = msg.contains('SocketException') || msg.contains('TimeoutException')
            ? 'Không kết nối được máy chủ (${ApiService.baseUrl}). Bấm biểu tượng bánh răng góc trên để đổi URL máy chủ hoặc dùng chế độ Offline.'
            : msg;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useOffline() async {
    await ApiService.enterOfflineGuest(fullName: _nameCtrl.text.trim());
    _finishAuth();
  }

  Future<void> _openServerConfig() async {
    final urlCtrl = TextEditingController(text: ApiService.baseUrl);
    String? testMsg;
    bool testing = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: _panel,
          title: const Text(
            'Cấu hình Máy chủ Cloud',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Nhập địa chỉ Backend API đã triển khai (Render / Railway / VPS) hoặc URL local:',
                style: TextStyle(fontSize: 12.5, color: _muted),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  hintText: 'https://nhom5-behavioral-ai-api.onrender.com',
                ),
              ),
              if (testMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  testMsg!,
                  style: TextStyle(
                    fontSize: 12,
                    color: testMsg!.startsWith('OK') ? _cyan : Colors.orangeAccent,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await ApiService.setCustomBaseUrl(null);
                urlCtrl.text = ApiService.baseUrl;
                setDlgState(() => testMsg = 'Đã đặt lại mặc định: ${ApiService.baseUrl}');
              },
              child: const Text('Mặc định', style: TextStyle(color: _muted)),
            ),
            TextButton(
              onPressed: testing
                  ? null
                  : () async {
                      setDlgState(() {
                        testing = true;
                        testMsg = 'Đang kiểm tra…';
                      });
                      await ApiService.setCustomBaseUrl(urlCtrl.text);
                      try {
                        final h = await ApiService.health();
                        setDlgState(() => testMsg = 'OK · Kết nối thành công (${h['gemini_model'] ?? 'AI Ready'})');
                      } catch (e) {
                        setDlgState(() => testMsg = 'Lỗi kết nối: $e');
                      } finally {
                        setDlgState(() => testing = false);
                      }
                    },
              child: const Text('Kiểm tra', style: TextStyle(color: _cyan)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _ink,
              ),
              onPressed: () async {
                await ApiService.setCustomBaseUrl(urlCtrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    urlCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ink,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (widget.allowBack)
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    )
                  else
                    const Row(
                      children: [
                        Icon(Icons.verified_user_outlined, color: _cyan, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'BEHAVIORAL AI · NHÓM 05',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ],
                    ),
                  IconButton(
                    onPressed: _openServerConfig,
                    icon: const Icon(Icons.settings_ethernet_rounded, color: Colors.white70),
                    tooltip: 'Cấu hình URL Máy chủ Cloud',
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'PHÂN TÍCH\nHÀNH VI AI',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  height: 1.02,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Đăng ký tài khoản để đồng bộ hồ sơ thẩm vấn, nhận diện nói dối FACS 478 điểm & gửi phản hồi trực tiếp.',
                style: TextStyle(color: _muted, fontSize: 13.5, height: 1.45),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _panel,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF313438)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _modeTab(
                        label: 'Đăng ký mới',
                        active: _isRegister,
                        onTap: () => setState(() {
                          _isRegister = true;
                          _error = null;
                        }),
                      ),
                    ),
                    Expanded(
                      child: _modeTab(
                        label: 'Đăng nhập',
                        active: !_isRegister,
                        onTap: () => setState(() {
                          _isRegister = false;
                          _error = null;
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _panel,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF313438)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_isRegister) ...[
                      const Text(
                        'Họ và tên',
                        style: TextStyle(fontSize: 12.5, color: _muted, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _nameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          hintText: 'Ví dụ: Trần Văn An',
                          prefixIcon: Icon(Icons.person_outline, color: _muted),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const Text(
                      'Email hoặc Số điện thoại',
                      style: TextStyle(fontSize: 12.5, color: _muted, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _contactCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        hintText: 'Ví dụ: 0912345678 hoặc email@gmail.com',
                        prefixIcon: Icon(Icons.alternate_email_rounded, color: _muted),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Mật khẩu',
                      style: TextStyle(fontSize: 12.5, color: _muted, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _passCtrl,
                      obscureText: _obscure,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        hintText: 'Tối thiểu 4 ký tự',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, color: _muted),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            color: _muted,
                          ),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Color(0xFFFFB4AB), fontSize: 12.5),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _cyan,
                          foregroundColor: _ink,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: _ink),
                              )
                            : Text(
                                _isRegister ? 'ĐĂNG KÝ & BẮT ĐẦU' : 'ĐĂNG NHẬP NGAY',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _panel2.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_outlined, color: _muted, size: 17),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Máy chủ: ${ApiService.baseUrl}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _busy ? null : _useOffline,
                child: const Text(
                  'Dùng chế độ Offline (Quét mặt trực tiếp không cần mạng)',
                  style: TextStyle(color: _muted, fontSize: 12.5, decoration: TextDecoration.underline),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeTab({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: active ? _ink : _muted,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}
