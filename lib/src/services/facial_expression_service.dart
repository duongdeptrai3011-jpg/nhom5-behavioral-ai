import 'dart:math' as math;
import 'dart:ui';

class FacialExpressionResult {
  final double mouthAspectRatio; // MAR
  final double smileRatio;       // AU12 / AU20 width ratio
  final double browFurrowRatio;  // AU4 approximation (căng thẳng/nhíu mày)
  final double browRaiseRatio;   // AU1+AU2 approximation (ngạc nhiên/chú ý)
  final bool isMouthOpen;
  final bool isSmiling;          // Cười tự nhiên (Duchenne)
  final bool isForcedSmile;      // Cười gượng / Nhe răng căng thẳng (AU20 không có AU6)
  final bool isLipPressed;       // Mím chặt môi che giấu (AU24)
  final bool isAsymmetric;       // Nhếch mép bất đối xứng (AU14)
  final bool isBrowFurrowed;
  final bool isBrowRaised;
  final String primaryExpression;
  final String behavioralSummary;

  const FacialExpressionResult({
    required this.mouthAspectRatio,
    required this.smileRatio,
    required this.browFurrowRatio,
    required this.browRaiseRatio,
    required this.isMouthOpen,
    required this.isSmiling,
    required this.isForcedSmile,
    required this.isLipPressed,
    required this.isAsymmetric,
    required this.isBrowFurrowed,
    required this.isBrowRaised,
    required this.primaryExpression,
    required this.behavioralSummary,
  });
}

class FacialExpressionService {
  double _distance(Offset a, Offset b) {
    return math.sqrt(math.pow(a.dx - b.dx, 2) + math.pow(a.dy - b.dy, 2));
  }

  FacialExpressionResult? analyze(List<Offset> points) {
    if (points.length < 468) return null;

    final leftEyeOuter = points[33];
    final rightEyeOuter = points[263];
    final eyeDistance = _distance(leftEyeOuter, rightEyeOuter);

    if (eyeDistance < 0.0001) return null;

    // Normalize all landmarks by counter-rotating around the eye midpoint by -rollAngle
    // so tilting the head NEVER causes false "nhếch mép" (asymmetric mouth) or false brow metrics!
    final eyeMid = Offset(
      (leftEyeOuter.dx + rightEyeOuter.dx) / 2,
      (leftEyeOuter.dy + rightEyeOuter.dy) / 2,
    );
    final rollRad = math.atan2(
      rightEyeOuter.dy - leftEyeOuter.dy,
      rightEyeOuter.dx - leftEyeOuter.dx,
    );
    final cosR = math.cos(-rollRad);
    final sinR = math.sin(-rollRad);

    Offset upright(int index) {
      final dx = points[index].dx - eyeMid.dx;
      final dy = points[index].dy - eyeMid.dy;
      return Offset(
        eyeMid.dx + dx * cosR - dy * sinR,
        eyeMid.dy + dx * sinR + dy * cosR,
      );
    }

    // Eye openness (EAR proxy) to distinguish real Duchenne smile (eyes crinkle/narrow)
    // from forced/clenched-teeth grimace (eyes stay wide open!)
    final leftEyeV = _distance(upright(159), upright(145));
    final leftEyeH = _distance(upright(33), upright(133));
    final rightEyeV = _distance(upright(386), upright(374));
    final rightEyeH = _distance(upright(362), upright(263));
    final avgEar = ((leftEyeH > 0 ? leftEyeV / leftEyeH : 0.28) +
            (rightEyeH > 0 ? rightEyeV / rightEyeH : 0.28)) /
        2.0;

    final mouthLeft = upright(61);
    final mouthRight = upright(291);
    final mouthTop = upright(13);
    final mouthBottom = upright(14);
    final lipOuterTop = upright(0);
    final lipOuterBottom = upright(17);

    final mouthWidth = _distance(mouthLeft, mouthRight);
    final mouthInnerHeight = _distance(mouthTop, mouthBottom);
    final lipTotalThickness = _distance(lipOuterTop, lipOuterBottom) / eyeDistance;

    // Mouth Aspect Ratio (MAR): inner opening / width
    final mar = mouthWidth > 0 ? (mouthInnerHeight / mouthWidth) : 0.0;
    final isMouthOpen = mar > 0.36;

    // Smile width & corner lift (in upright head frame)
    final smileWidthRatio = mouthWidth / eyeDistance;
    final mouthCenterY = (mouthTop.dy + mouthBottom.dy) / 2;
    final cornerAvgY = (mouthLeft.dy + mouthRight.dy) / 2;
    final upwardTilt = (mouthCenterY - cornerAvgY) / eyeDistance;

    // True mouth asymmetry (smirk / contempt AU14) relative to eye axis
    final cornerDiffY = (mouthLeft.dy - mouthRight.dy).abs() / eyeDistance;
    final isAsymmetric = cornerDiffY > 0.048 && smileWidthRatio > 0.45;

    // Lip press (AU24 — withholding / suppressing speech)
    final isLipPressed = lipTotalThickness < 0.092 && !isMouthOpen && smileWidthRatio < 0.54;

    // Brow furrow (AU4) & Brow raise (AU1+AU2)
    final browInnerDist = _distance(upright(55), upright(285)) / eyeDistance;
    final isBrowFurrowed = browInnerDist < 0.295;

    final leftBrowDist = (upright(159).dy - upright(105).dy) / eyeDistance;
    final rightBrowDist = (upright(386).dy - upright(334).dy) / eyeDistance;
    final avgBrowHeight = (leftBrowDist + rightBrowDist) / 2;
    final isBrowRaised = avgBrowHeight > 0.31;

    // Distinguish FORCED / GRIMACE SMILE (nhe răng / cười gượng / căng cứng)
    // vs GENUINE DUCHENNE SMILE (cười tự nhiên có nheo mắt AU6 + khóe miệng nâng rõ)
    final isWideMouth = smileWidthRatio > 0.53;
    final isTeethClenchedOrWideEyes =
        (smileWidthRatio > 0.57 && avgEar > 0.245) ||
        (isWideMouth && mar > 0.14 && avgEar > 0.255) ||
        (isWideMouth && upwardTilt < 0.012);

    final isForcedSmile = isWideMouth && (isTeethClenchedOrWideEyes || isBrowFurrowed || isBrowRaised);
    final isSmiling = isWideMouth && !isForcedSmile && upwardTilt >= 0.012;

    String primary;
    String summary;

    if (isForcedSmile) {
      primary = 'CƯỜI GƯỢNG / NHE RĂNG CĂNG THẲNG';
      summary = 'Phát hiện kéo căng cơ miệng (AU20) nhưng mắt mở to, thiếu nheo mắt tự nhiên (AU6) — dấu hiệu che giấu hoặc căng thẳng!';
    } else if (isBrowFurrowed && isLipPressed) {
      primary = 'CĂNG THẲNG / MÍM MÔI CHE GIẤU';
      summary = 'Kết hợp nhíu mày (AU4) và mím chặt môi (AU24) — dấu hiệu kìm nén thông tin mạnh.';
    } else if (isBrowFurrowed) {
      primary = 'NHÍU MÀY / CĂNG THẲNG (AU4)';
      summary = 'Khoảng cách hai đầu chân mày thu hẹp — thể hiện áp lực tâm lý hoặc phòng thủ.';
    } else if (isAsymmetric) {
      primary = 'NHẾCH MÉP / BẤT ĐỐI XỨNG (AU14)';
      summary = 'Hai khóe miệng lệch rõ rệt — vi biểu cảm khinh khỉnh hoặc thiếu thành thật.';
    } else if (isLipPressed) {
      primary = 'MÍM CHẶT MÔI / KÌM NÉN (AU24)';
      summary = 'Độ dày môi thu hẹp do mím chặt — dấu hiệu đang do dự hoặc giấu điều muốn nói.';
    } else if (isBrowRaised && isMouthOpen) {
      primary = 'GIẬT MÌNH / NGẠC NHIÊN CAO';
      summary = 'Chân mày nâng cao (AU1+2) kết hợp mở miệng đột ngột (AU25).';
    } else if (isBrowRaised) {
      primary = 'NHƯỚN MÀY / CẢNH GIÁC (AU1+2)';
      summary = 'Chân mày nâng cao so với ổ mắt — trạng thái cảnh giác hoặc bất ngờ.';
    } else if (isSmiling) {
      primary = 'MỈM CƯỜI TỰ NHIÊN (DUCHENNE)';
      summary = 'Khóe miệng nâng đều (AU12) kết hợp cơ mắt thả lỏng tự nhiên (AU6).';
    } else if (isMouthOpen) {
      primary = 'MỞ MIỆNG / ĐANG TRẢ LỜI';
      summary = 'Khẩu hình mở (AU25), đang phát âm hoặc phản hồi câu hỏi.';
    } else {
      primary = 'TRUNG TÍNH / BÌNH TĨNH';
      summary = 'Cơ mặt thả lỏng cân đối, không ghi nhận biến dạng vi biểu cảm bất thường.';
    }

    return FacialExpressionResult(
      mouthAspectRatio: mar,
      smileRatio: smileWidthRatio,
      browFurrowRatio: browInnerDist,
      browRaiseRatio: avgBrowHeight,
      isMouthOpen: isMouthOpen,
      isSmiling: isSmiling,
      isForcedSmile: isForcedSmile,
      isLipPressed: isLipPressed,
      isAsymmetric: isAsymmetric,
      isBrowFurrowed: isBrowFurrowed,
      isBrowRaised: isBrowRaised,
      primaryExpression: primary,
      behavioralSummary: summary,
    );
  }
}
