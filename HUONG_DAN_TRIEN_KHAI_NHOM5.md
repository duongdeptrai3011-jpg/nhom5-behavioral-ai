# HƯỚNG DẪN TRIỂN KHAI – MARKETING – THU THẬP PHẢN HỒI (NHÓM 05 · LỚP PM28.18)

Tài liệu hướng dẫn từng bước để **Nhóm 05** hoàn thành đủ 3 đầu việc tuần tới:
1. **Đẩy Backend + Web lên domain thật & Đẩy App lên kho ứng dụng** (không gửi file APK rời qua chat).
2. **Marketing đạt tối thiểu 100 khách hàng có tài khoản đầy đủ**.
3. **Thu thập tối thiểu 10 ý kiến góp ý sản phẩm** và xuất file Excel/CSV nộp giảng viên.

---

## PHẦN 1: CÁC FILE ĐÃ TẠO SẴN TRONG DỰ ÁN

- **Backend Cloud & Quản lý 100 người dùng + Góp ý (`backend/`):**
  - `backend/app/db.py`: Cơ sở dữ liệu SQLite (`users`, `feedbacks`), mã hóa mật khẩu PBKDF2-HMAC-SHA256, hỗ trợ đồng bộ tự động sang Google Sheets qua biến `GOOGLE_SHEET_WEBHOOK`.
  - `backend/app/main.py`: Đã thêm các API `/auth/register`, `/auth/login`, `/feedback`, trang báo cáo trực tiếp **`/admin`**, **`/admin/stats`**, xuất Excel **`/admin/export/users.csv`** & **`/admin/export/feedbacks.csv`**, và phục vụ luôn Web Portal tại **`/portal`**.
  - `backend/Dockerfile` & `backend/render.yaml`: Cấu hình đẩy thẳng lên **Render.com** miễn phí.
- **App Android (`lib/` & `android/`):**
  - `lib/src/screens/auth_screen.dart`: Màn hình Đăng ký / Đăng nhập tài khoản + nút cấu hình URL Máy chủ Cloud (`settings_ethernet`) + chế độ Offline dự phòng.
  - `lib/src/screens/home_screen.dart`: Thêm nút Quản lý Tài khoản / Đổi URL Máy chủ và hộp thoại **Gửi Ý Kiến Góp Ý Sản Phẩm (1–5 sao + chủ đề + nội dung)**.
  - `android/app/nhom5-release-key.jks` + `android/key.properties` + `android/app/build.gradle.kts`: Chữ ký số phát hành (`com.nhom5.behavioralai`, tên hiển thị **`Behavioral AI`**).
  - File thành phẩm đã ký số để nộp lên kho:
    - **`Nhom_5_Behavioral_AI_Signed.apk`** (nộp lên **Aptoide**, **Samsung Galaxy Store**, **Huawei AppGallery**, **APKPure**).
    - **`Nhom_5_Behavioral_AI_Signed.aab`** (nộp lên **Google Play Console**).
- **Web App & Landing Page (`web_portal/`):**
  - Đầy đủ giao diện Đăng ký/Đăng nhập, link 1-chạm tải App từ Kho, Quét khuôn mặt WebRTC 478 điểm + Thẩm vấn 5 câu, Trợ lý Tâm lý AI, Form Góp ý 1–5 sao.
  - `web_portal/vercel.json` & `web_portal/netlify.toml`: Sẵn sàng trỏ domain thật (`.id.vn`, `.com`).

---

## PHẦN 2: TRIỂN KHAI LÊN INTERNET (LÀM TRONG 20 PHÚT)

### Bước 1: Đưa Backend lên Cloud (Render.com - Miễn phí)
1. Đưa thư mục dự án lên **GitHub** (khuyên dùng repo private hoặc bỏ `backend/.env` và `android/app/nhom5-release-key.jks` ra khỏi commit công khai).
2. Đăng nhập [render.com](https://render.com) → bấm **New + → Blueprint** (hoặc **Web Service** chọn Root Directory là `backend`, Runtime: **Docker**).
3. Trong phần **Environment Variables** trên Render, điền:
   - `GEMINI_API_KEY`: `<API key Gemini của nhóm>`
   - `GEMINI_MODEL`: `gemini-2.5-flash` (hoặc model nhóm đang dùng)
   - `DB_PATH`: `/app/data/behavioral_ai.db` (khuyên gắn Disk hoặc thêm `GOOGLE_SHEET_WEBHOOK` ở Bước 1b để không bao giờ mất dữ liệu user khi Render khởi động lại container miễn phí).
4. Sau khi Deploy xong, Render sẽ cấp link dạng: `https://nhom5-behavioral-ai-api.onrender.com`.
   - Vào `/health` để kiểm tra `"status": "ok"`.
   - Vào `/admin` để xem Bảng theo dõi mục tiêu **100 Users & 10 Feedbacks**.

> **Mẹo quan trọng cho gói Render Free (tránh mất dữ liệu khi sleep):**
> Tạo 1 Google Sheet có 2 sheet tên `Users` và `Feedbacks`, vào **Extensions → Apps Script** dán webhook nhận POST JSON để sao lưu mọi lượt đăng ký/góp ý theo thời gian thực, rồi dán link Web App Script đó vào biến `GOOGLE_SHEET_WEBHOOK` trên Render!

### Bước 2: Đẩy Web Portal lên Domain thật (`.id.vn` + Vercel)
1. Mở file `web_portal/config.js`, sửa dòng:
   ```js
   var DEFAULT_CLOUD_API = "https://<LINK-RENDER-CUA-NHOM>.onrender.com";
   ```
   và điền link Aptoide / Galaxy Store thật vào mục `STORES`.
2. Đẩy thư mục `web_portal/` lên **Vercel** (`npx vercel --prod` trong thư mục `web_portal`) hoặc **Netlify Drop** (kéo thả cả thư mục `web_portal/`).
3. Đăng ký tên miền sinh viên **`.id.vn` miễn phí** tại Tenten / iNET / PA Vietnam (cần CCCD + email `.edu.vn`), ví dụ `behavioral-nhom5.id.vn`, rồi trỏ bản ghi DNS (CNAME/A) theo hướng dẫn của Vercel → hoàn tất HTTPS domain thật!

### Bước 3: Đẩy App Android lên Kho Ứng Dụng (Không gửi APK rời)
1. **Kênh nhanh nhất có link trong ngày (Aptoide):**
   - Tạo tài khoản Developer miễn phí tại [aptoide.com](https://www.aptoide.com) / Aptoide Uploader.
   - Tải lên file **`Nhom_5_Behavioral_AI_Signed.apk`** kèm icon & 3 ảnh chụp màn hình.
   - Sau khi duyệt (thường rất nhanh), bạn có link dạng `https://<ten-app>.en.aptoide.com/app` → dán vào `web_portal/config.js`.
2. **Samsung Galaxy Store & Huawei AppGallery:**
   - Đăng ký Developer Portal của Samsung / Huawei (miễn phí), tải file **`Nhom_5_Behavioral_AI_Signed.apk`** lên để phủ người dùng Samsung/Huawei tại Việt Nam.
3. **Google Play (CH Play):**
   - Nếu nhóm có tài khoản Google Play Console (phí 25 USD trọn đời): tải lên file **`Nhom_5_Behavioral_AI_Signed.aab`** (tạo Closed Testing trước để mời đủ người dùng thử).

> **Lưu ý khi build lại APK/AAB trỏ thẳng về Server Cloud:**
> Khi có link Render thật rồi, bạn build lại 1 lệnh để người cài App từ Kho tự động kết nối vào Cloud (không cần tự gõ URL):
> ```bash
> flutter build apk --release --dart-define=API_BASE_URL=https://<LINK-RENDER-CUA-NHOM>.onrender.com
> flutter build appbundle --release --dart-define=API_BASE_URL=https://<LINK-RENDER-CUA-NHOM>.onrender.com
> ```

---

## PHẦN 3: KẾ HOẠCH MARKETING ĐẠT 100 TÀI KHOẢN & 10+ GÓP Ý

### Mục tiêu & Kênh phân bổ KPI (cho nhóm)
- **Zalo & Facebook cá nhân / nhóm lớp / CLB sinh viên (40–50 user):**
  - Đăng bài kèm link Web (`https://<domain-cua-nhom>.id.vn`) + hướng dẫn cài từ Aptoide + ảnh/video ngắn 15s test "nói dối bị bắt bài".
- **Nhóm Facebook Review App / Sinh viên CNTT / Hỏi đáp AI (25–30 user):**
  - Kêu gọi trải nghiệm miễn phí + tặng prompt hỏi đáp tâm lý, nhờ bình luận góp ý trực tiếp trong phần **Gửi góp ý** của App/Web.
- **TikTok / Reels / Shorts (20–30 user):**
  - Quay 1 video 20 giây cảnh 2 người chơi trò "Thẩm vấn 5 câu thật hay giả" bằng điện thoại (máy quét nhảy từ 90% xuống 34% khi cười gượng / nhếch mép), gắn link domain ở bio/bình luận ghim.
- **Telegram / Discord cộng đồng sinh viên & Tester chéo (10–20 user):**
  - Mời các nhóm khác trong lớp PM28.18 test chéo lẫn nhau (mỗi người tạo 1 tài khoản thật + gửi 1 feedback thật).

### Mẫu Caption Đăng Zalo / Facebook / Telegram (Copy dùng ngay)
> 🔥 **THỬ THÁCH THẨM VẤN 5 CÂU – BẠN CÓ NÓI DỐI ĐƯỢC AI KHÔNG?**
> Nhóm 05 (Lớp PM28.18) vừa ra mắt ứng dụng **Behavioral AI – Phân tích hành vi & phát hiện dấu hiệu nói dối** bằng công nghệ quét khuôn mặt **478 điểm FACS** + **Trợ lý tâm lý Gemini**!
>
> 👉 Trải nghiệm ngay trên Web (không cần cài): `https://<domain-nhom>.id.vn`
> 📲 Hoặc cài App Android chính thức trên Aptoide: `https://<link-aptoide>`
>
> 🙏 Nhờ anh em/bạn bè **Đăng ký 1 tài khoản**, thử ngay màn **Quét mặt 5 câu** và gửi giúp nhóm **1 dòng góp ý đánh giá** ngay trong App/Web để tụi mình hoàn thiện đồ án tuần này nhé! Cảm ơn mọi người rất nhiều ❤️

### Thu thập & Xuất báo cáo nộp Giảng viên
1. Truy cập `https://<LINK-RENDER-CUA-NHOM>.onrender.com/admin`.
2. Theo dõi thanh tiến độ real-time: **Tổng tài khoản / 100** và **Ý kiến góp ý / 10**.
3. Bấm 2 nút tải ngay trên trang `/admin`:
   - `⬇ Xuất Excel danh sách 100 tài khoản (.CSV)` (`/admin/export/users.csv`)
   - `⬇ Xuất Excel góp ý người dùng (.CSV)` (`/admin/export/feedbacks.csv`)
4. Chụp màn hình Dashboard `/admin` + mở 2 file CSV bằng Excel làm minh chứng báo cáo tuần!
