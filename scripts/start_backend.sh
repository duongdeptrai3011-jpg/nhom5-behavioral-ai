#!/bin/bash
set -e

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/backend"

command -v python3 >/dev/null 2>&1 || { echo "[LỖI] Cần Python 3 để chạy backend."; exit 1; }

# Kiểm tra FFmpeg (khuyến nghị cho Hume audio conversion)
if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "[INFO] Chưa tìm thấy FFmpeg. Để dùng Hume audio conversion đầy đủ, hãy cài: brew install ffmpeg"
  echo "[INFO] Backend vẫn hoạt động tốt với Gemini Audio & Video analysis."
fi

# Khởi tạo venv nếu chưa có
if [ ! -d .venv ]; then
  echo "Đang tạo môi trường ảo Python .venv..."
  python3 -m venv .venv
fi

source .venv/bin/activate
python -m pip install --upgrade pip --quiet
echo "Cài đặt các gói thư viện backend..."
pip install -r requirements.txt --quiet

if [ ! -f .env ]; then
  cp .env.example .env
  echo "[INFO] Đã tạo file backend/.env từ .env.example. Vui lòng thêm GEMINI_API_KEY nếu cần dùng AI."
fi

echo ""
echo "=========================================================="
echo "  AI BEHAVIORAL ANALYZER BACKEND ONLINE                   "
echo "  Địa chỉ: http://127.0.0.1:8000                           "
echo "  Tài liệu API (Swagger UI): http://127.0.0.1:8000/docs    "
echo "=========================================================="
echo ""

uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
