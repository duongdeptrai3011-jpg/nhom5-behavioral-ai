# AI BEHAVIORAL ANALYZER — HƯỚNG DẪN HOÀN THIỆN (MACBOOK M2)

Nền tảng phân tích hành vi phi ngôn ngữ và tín hiệu biểu cảm đa phương thức (Multimodal Behavioral Analysis Platform) chạy trên Flutter (client) và FastAPI (backend), tối ưu cho macOS Apple Silicon (M2).

---

## 1. Trạng thái hoàn thiện của dự án

Toàn bộ các phân hệ đã được hoàn thiện mã nguồn, vượt qua kiểm tra `flutter analyze` (0 lỗi, 0 cảnh báo) và biên dịch thành công file APK Release:

| Phân hệ | Công nghệ cốt lõi | Trạng thái |
| :--- | :--- | :--- |
| **Live Face Mesh Scanner** | MediaPipe FaceMesh V2 on-device isolate | **Hoàn thiện** (478 landmarks, 10 iris points, EAR, Blink, Head Pose, Gaze, Smile AU12, Brow Furrow AU4, MAR, Snapshot to Vault, chuyển camera trước/sau) |
| **Video Behavioral Analysis** | `video_player` + Gemini Multimodal Video | **Hoàn thiện** (Trình phát video xem trực tiếp, phân tích tác phong, tiếp xúc mắt, cử động đầu và dòng sự kiện theo thời gian) |
| **Voice & Prosody Analysis** | `record` + Gemini Audio / Hume AI | **Hoàn thiện** (Ghi âm trực tiếp từ micro hoặc tải file, đo lường năng lượng âm thanh, tốc độ nói, khoảng ngập ngừng, phổ cảm xúc) |
| **Evidence Vault & Integrity** | SHA-256 Cryptographic Hashing | **Hoàn thiện** (Lưu trữ bản sao chứng cứ, sinh mã băm SHA-256, nút kiểm tra tính toàn vẹn trực tiếp chống can thiệp/chỉnh sửa) |
| **AI Insights Assistant** | Google Gemini API (v1beta / `gemini-2.0-flash`) | **Hoàn thiện** (Hỏi đáp ngữ cảnh gắn kèm dữ liệu phân tích video/âm thanh/khuôn mặt, có chip gợi ý câu hỏi khoa học) |
| **Backend API** | FastAPI + Python 3.9+ + Uvicorn | **Hoàn thiện** (Hỗ trợ định tuyến thông minh giữa Gemini và Hume, cơ chế fallback tự động nếu thiếu FFmpeg) |

---

## 2. Kiến trúc & Công nghệ

### Client (Flutter)
- **Dart SDK**: `>=3.4.0 <4.0.0`, tương thích Flutter stable 3.47+.
- **Giao diện**: Cyberpunk Dark Futuristic UI (Tone màu Dark Ink `#07090D` kết hợp Cyan Cyber `#65D9E8`).
- **MediaPipe Face Mesh**: Xử lý 478 landmarks trên luồng isolate riêng biệt, duy trì 30-60 FPS mượt mà.
- **Eye & Gaze Tracking**: Thuật toán Eye Aspect Ratio (EAR) theo dõi tần số chớp mắt, tọa độ mống mắt (Iris) xác định hướng nhìn 2 chiều (Ngang / Dọc).
- **Head Pose Estimation**: Tính toán góc nghiêng Yaw, Pitch, Roll từ tọa độ mắt, mũi và cằm.
- **Action Units (AU)**:
  - MAR (Mouth Aspect Ratio): Phát hiện mở miệng / phát biểu.
  - Smile Ratio (AU12): Độ giãn khóe miệng và góc nâng cơ cười.
  - Brow Furrow (AU4): Khoảng cách thu hẹp đầu chân mày khi tập trung cao hoặc căng thẳng.
  - Brow Raise (AU1+AU2): Chân mày nâng cao khi chú ý hoặc ngạc nhiên.
- **Multimedia**: Hỗ trợ xem lại video qua `video_player` và ghi âm trực tiếp qua `record`.

### Backend (FastAPI)
- **FastAPI / Uvicorn**: Cung cấp API tại `http://127.0.0.1:8000` (hoặc `http://10.0.2.2:8000` từ Android Emulator).
- **Dual-Engine Audio**: Hỗ trợ phân tích âm thanh bằng **Gemini Multimodal** (không phụ thuộc bắt buộc vào Hume) hoặc **Hume AI Expression Measurement**.
- **Video Understanding**: Phân tích đoạn video (MP4/MOV) để trích xuất các mốc thời gian hành vi, tiếp xúc mắt và ngôn ngữ cơ thể.
- **Fallback FFmpeg**: Nếu máy chưa có FFmpeg, backend tự động định tuyến sang Gemini Multimodal Audio không cần chuyển đổi định dạng.

---

## 3. Cài đặt và Chạy trên macOS M2

### Bước 1: Kiểm tra môi trường
Mở Terminal tại thư mục dự án:
```bash
cd /Users/tranchieuduong/Desktop/AI_BEHAVIORAL_ANALYZER_MAC_M2
chmod +x *.sh scripts/*.sh
./check_environment.sh
```

### Bước 2: Cấu hình API Key (Backend)
Mở file `backend/.env` và điền API Key:
```env
# Lấy miễn phí tại: https://aistudio.google.com/apikey
GEMINI_API_KEY=AIzaSy...
GEMINI_MODEL=gemini-2.0-flash

# Tùy chọn (nếu có tài khoản Hume AI): https://platform.hume.ai/
HUME_API_KEY=
```

### Bước 3: Khởi chạy Backend
```bash
./scripts/start_backend.sh
```
Backend sẽ tự động thiết lập Python virtualenv, cài thư viện và khởi chạy tại:
- API Root: `http://127.0.0.1:8000`
- Kiểm tra sức khỏe: `http://127.0.0.1:8000/health`
- Swagger UI tài liệu: `http://127.0.0.1:8000/docs`

### Bước 4: Chạy ứng dụng trên Android Emulator
Mở thêm một cửa sổ Terminal mới:
```bash
./run_android.sh
```
Script sẽ tự kết nối Android Emulator (`emulator-5554`) với backend thông qua địa chỉ `http://10.0.2.2:8000`.

### Bước 5: Build file APK cài đặt
Để đóng gói bản phát hành release:
```bash
./build_apk.sh
```
File APK hoàn thiện được xuất tại:
`build/app/outputs/flutter-apk/app-release.apk`

---

## 4. Hướng dẫn sử dụng các tính năng

1. **Tab Home (Dashboard)**: Xem tổng quan hệ thống, trạng thái kết nối backend và các phím tắt truy cập nhanh.
2. **Tab Scanner (Khuôn mặt thời gian thực)**:
   - Nhấn **START FACE SCANNER** để mở camera.
   - Quan sát lưới 478 điểm MediaPipe Face Mesh và 10 điểm mống mắt.
   - Xem trực tiếp các chỉ số: EAR, Blink Count, MAR, Nụ cười AU12, Nhíu mày AU4, Hướng nhìn, Góc đầu Yaw/Pitch/Roll.
   - Nhấn **SAVE SNAPSHOT** để niêm phong ngay các chỉ số hiện tại vào Evidence Vault.
   - Nhấn icon đổi camera góc phải trên cùng để chuyển đổi giữa camera trước và sau.
3. **Tab Video (Phân tích Video)**:
   - Nhấn **CHỌN VIDEO** để tải clip MP4/MOV.
   - Xem video phát trực tiếp với thanh tua thời gian và nút Play/Pause.
   - Nhấn **Phân tích video với Gemini AI** để nhận bản đánh giá tác phong, độ ổn định ánh nhìn và dòng sự kiện timeline.
   - Nhấn **Lưu vào Vault** để bảo quản video kèm mã băm SHA-256.
4. **Tab Voice (Phân tích Giọng nói)**:
   - Nhấn **GHI ÂM TRỰC TIẾP** để thu âm giọng nói bằng micro, hoặc nhấn **CHỌN FILE AUDIO** để nạp file có sẵn.
   - Lựa chọn engine: Tự động (Auto), Gemini Multimodal, hoặc Hume AI.
   - Xem biểu đồ thanh phần trăm các sắc thái cảm xúc (Bình tĩnh, Tự tin, Do dự, v.v.) và chỉ số âm học.
5. **Tab Vault (Kho Chứng cứ)**:
   - Danh sách toàn bộ media và snapshot đã được lưu kèm mã băm SHA-256 duy nhất.
   - Nhấn **KIỂM TRA TÍNH TOÀN VẸN** để hệ thống tự động băm lại file trên ổ đĩa và đối soát tính toàn vẹn (hiển thị tích xanh nếu khớp tuyệt đối, cảnh báo đỏ nếu file bị sửa đổi trái phép).
6. **Tab Insights (Trợ lý AI)**:
   - Đặt câu hỏi tự do hoặc chọn các chip gợi ý: "Tóm tắt biểu cảm chính", "Đánh giá mức độ tự tin", "Giải nghĩa chỉ số EAR".
   - Dữ liệu từ tab Video hoặc Voice sẽ tự động được đính kèm vào phiên đối thoại để AI giải nghĩa chính xác.

---

## 5. Khuyến cáo khoa học bắt buộc

> [!IMPORTANT]
> **GIỚI HẠN KHOA HỌC:**
> Toàn bộ các chỉ số được đo đạc (tần số chớp mắt, hướng nhìn, góc quay đầu, khẩu hình, phổ âm thanh) là **các tín hiệu quan sát khách quan từ mô hình học máy**. 
> - Chúng **KHÔNG PHẢI** là công cụ phát hiện nói dối (lie detector).
> - Chúng **KHÔNG THỂ** khẳng định chắc chắn cảm xúc nội tâm, ý định hay nhân cách của đối tượng.
> - Không sử dụng ứng dụng này làm bằng chứng kết tội, quyết định tuyển dụng độc lập hoặc các quyết định pháp lý ảnh hưởng đến quyền lợi cá nhân.
