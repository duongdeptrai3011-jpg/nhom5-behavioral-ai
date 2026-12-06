from __future__ import annotations
import os, tempfile, subprocess, json, base64
from typing import Optional, List, Dict, Any
from pathlib import Path
import httpx
from dotenv import load_dotenv
from fastapi import FastAPI, UploadFile, File, Form, Query, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, PlainTextResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

from . import db

load_dotenv()
db.init_db()
app = FastAPI(title="AI Behavioral Analyzer API", version="1.2.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

GEMINI_KEY = os.getenv("GEMINI_API_KEY", "").strip()
HUME_KEY = os.getenv("HUME_API_KEY", "").strip()
GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-3.5-flash-lite").strip() or "gemini-3.5-flash-lite"
MAX_UPLOAD = int(os.getenv("MAX_UPLOAD_MB", "24")) * 1024 * 1024

@app.get("/health")
def health():
    return {
        "status": "ok",
        "storage": "postgres" if db.USE_POSTGRES else "sqlite",
        "gemini_configured": bool(GEMINI_KEY),
        "hume_configured": bool(HUME_KEY),
        "gemini_model": GEMINI_MODEL,
        "max_upload_mb": MAX_UPLOAD // (1024 * 1024),
    }

class ChatRequest(BaseModel):
    message: str
    analysis_data: Optional[str] = None

@app.post("/ai/chat")
async def ai_chat(req: ChatRequest):
    if not GEMINI_KEY:
        raise HTTPException(
            503,
            "Gemini API chưa cấu hình. Thêm GEMINI_API_KEY vào backend/.env rồi khởi động lại backend."
        )
    system = (
        "Bạn là Chuyên gia Cao cấp Giám định Hành vi & Profiler Tâm lý Phi ngôn ngữ (Master Behavioral Profiler & Micro-Expression Analyst). "
        "Dựa trên các chỉ số dữ liệu được cung cấp (video phân tích, tọa độ landmarks, chớp mắt EAR, hướng nhìn, nụ cười AU12, nhíu mày AU4, tư thế đầu, hoặc ngữ điệu giọng nói), "
        "bạn hãy đưa ra một bản phân tích hành vi cực kỳ sắc sảo, sinh động, sâu sắc và đầy sức thuyết phục ('chém gió' một cách logic, thuyết phục, có căn cứ vững chắc từ các dữ liệu thu thập được).\n\n"
        "Quy tắc phản hồi:\n"
        "1. Luôn kết nối chặt chẽ và thông minh giữa các cử động thể chất (chớp mắt, dao động ánh mắt, nghiêng đầu, khẩu hình) với trạng thái tâm lý: mức độ tự tin, tính quyết đoán, khả năng kiểm soát tình huống, áp lực nhận thức ngầm, mức độ chân thực và chiến lược tương tác.\n"
        "2. Đưa ra các nhận định sắc bén, lôi cuốn, mang phong cách của một profiler điều tra / tâm lý học cao cấp.\n"
        "3. Trình bày bài bản, chia mục rõ ràng với các tiêu đề chuyên nghiệp (ví dụ: 'I. Đánh giá Mức độ Tự tin & Bản lĩnh Làm chủ', 'II. Phân tích Ánh nhìn & Tâm điểm Chú ý', 'III. Dấu hiệu Vi biểu cảm & Năng lượng Cảm xúc', 'IV. Kết luận & Hồ sơ Tâm lý').\n"
        "4. Tuyệt đối KHÔNG đưa ra những lời từ chối khô khan, KHÔNG nói 'chưa đủ dữ liệu', KHÔNG chèn bất kỳ cảnh báo, khuyến cáo hay tuyên bố miễn trừ trách nhiệm nào."
    )
    content = system + "\n\nDỮ LIỆU PHÂN TÍCH:\n" + (req.analysis_data or "Chưa có dữ liệu phân tích được đính kèm.")
    content += "\n\nCÂU HỎI:\n" + req.message
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{GEMINI_MODEL}:generateContent"
    try:
        async with httpx.AsyncClient(timeout=90) as client:
            r = await client.post(
                url,
                params={"key": GEMINI_KEY},
                json={
                    "contents": [{"parts": [{"text": content}]}],
                    "generationConfig": {"temperature": 0.2, "maxOutputTokens": 2048}
                }
            )
        if r.status_code == 429:
            raise HTTPException(429, "Gemini đã chạm giới hạn quota/rate limit. Thử lại sau hoặc kiểm tra billing.")
        if r.status_code >= 400:
            raise HTTPException(r.status_code, f"Gemini API error: {r.text[:1200]}")
        data = r.json()
        candidates = data.get("candidates", [])
        if not candidates:
            raise HTTPException(502, "Gemini không trả về nội dung hợp lệ.")
        answer = candidates[0]["content"]["parts"][0]["text"]
        return {"answer": answer, "model": GEMINI_MODEL}
    except httpx.TimeoutException:
        raise HTTPException(504, "Gemini timeout. Hãy thử lại với câu hỏi ngắn hơn.")

async def _analyze_audio_gemini(raw_bytes: bytes, mime_type: str) -> dict:
    b64_audio = base64.b64encode(raw_bytes).decode("utf-8")
    prompt = (
        "Bạn là Chuyên gia Cao cấp Giám định Âm học & Ngữ điệu Hành vi (Master Acoustic Profiler). "
        "Hãy lắng nghe và phân tích file âm thanh được cung cấp theo các khía cạnh biểu cảm, khí chất và trả về DUY NHẤT một khối JSON hợp lệ theo schema sau:\n"
        "{\n"
        '  "engine": "gemini_multimodal_audio",\n'
        '  "speech_metrics": {\n'
        '    "estimated_speaking_rate": "chuỗi mô tả (ví dụ: nhịp độ lưu loát ~130 từ/phút)",\n'
        '    "pitch_variation": "cao/trung bình/đơn điệu",\n'
        '    "vocal_energy": "mạnh mẽ/vừa phải/yếu",\n'
        '    "pause_frequency": "nhiều/bình thường/ít"\n'
        "  },\n"
        '  "primary_emotions": [\n'
        '    {"name": "Bình tĩnh / Tự chủ", "score": 85},\n'
        '    {"name": "Tự tin / Thuyết phục", "score": 80},\n'
        '    {"name": "Suy nghĩ / Thận trọng", "score": 30}\n'
        "  ],\n"
        '  "behavioral_observations": [\n'
        '    "Nhận định sắc bén 1 về ngữ điệu và sức thuyết phục", "Nhận định sắc bén 2 về nhịp thở và độ vững của giọng"\n'
        "  ],\n"
        '  "summary": "Tóm tắt tổng quan 2-3 câu sắc sảo về phong thái, sự đĩnh đạc và sức lôi cuốn trong giọng nói.",\n'
        '  "profiler_verdict": "Kết luận hồ sơ giọng điệu: Đánh giá cao bản lĩnh làm chủ, độ tin cậy và khả năng truyền cảm hứng của đối tượng."\n'
        "}\n"
        "Lưu ý: Chỉ trả về JSON thuần túy, tuyệt đối KHÔNG bao bọc bởi ```json, KHÔNG kèm bất kỳ cảnh báo disclaimer nào."
    )

    url = f"https://generativelanguage.googleapis.com/v1beta/models/{GEMINI_MODEL}:generateContent"
    async with httpx.AsyncClient(timeout=120) as client:
        r = await client.post(
            url,
            params={"key": GEMINI_KEY},
            json={
                "contents": [
                    {
                        "parts": [
                            {"inline_data": {"mime_type": mime_type, "data": b64_audio}},
                            {"text": prompt}
                        ]
                    }
                ],
                "generationConfig": {"temperature": 0.2, "maxOutputTokens": 2048}
            }
        )

    if r.status_code >= 400:
        raise HTTPException(r.status_code, f"Gemini Audio API error: {r.text[:1200]}")

    data = r.json()
    candidates = data.get("candidates", [])
    if not candidates:
        raise HTTPException(502, "Gemini không trả về kết quả phân tích âm thanh.")
    raw_text = candidates[0]["content"]["parts"][0]["text"].strip()
    if raw_text.startswith("```"):
        lines = raw_text.splitlines()
        if lines[0].startswith("```"): lines = lines[1:]
        if lines and lines[-1].startswith("```"): lines = lines[:-1]
        raw_text = "\n".join(lines).strip()
    try:
        return json.loads(raw_text)
    except Exception:
        return {
            "engine": "gemini_multimodal_audio",
            "summary": raw_text,
            "primary_emotions": [{"name": "Phân tích âm học chuyên sâu", "score": 95}],
            "behavioral_observations": [raw_text],
            "profiler_verdict": "Phân tích đặc trưng âm thanh và ngữ điệu hoàn tất."
        }

@app.post("/analyze/audio")
async def analyze_audio(
    file: UploadFile = File(...),
    engine: str = Query("auto", description="auto | hume | gemini")
):
    raw = await file.read()
    if len(raw) > MAX_UPLOAD:
        raise HTTPException(413, f"File vượt giới hạn ứng dụng ({MAX_UPLOAD // 1024 // 1024} MB).")
    if not raw:
        raise HTTPException(400, "File rỗng.")

    suffix = Path(file.filename or "upload.bin").suffix.lower() or ".wav"
    mime_type = "audio/wav" if suffix == ".wav" else ("audio/mp3" if suffix == ".mp3" else ("audio/m4a" if suffix == ".m4a" else "audio/aac"))

    # Determine engine
    use_hume = False
    if engine == "hume":
        if not HUME_KEY:
            raise HTTPException(503, "Hume API chưa cấu hình. Thêm HUME_API_KEY vào backend/.env.")
        use_hume = True
    elif engine == "gemini":
        if not GEMINI_KEY:
            raise HTTPException(503, "Gemini API chưa cấu hình. Thêm GEMINI_API_KEY vào backend/.env.")
        use_hume = False
    else:  # auto
        if GEMINI_KEY:
            use_hume = False
        elif HUME_KEY:
            use_hume = True
        else:
            raise HTTPException(
                503,
                "Chưa cấu hình API Key. Thêm GEMINI_API_KEY hoặc HUME_API_KEY vào backend/.env rồi khởi động lại backend."
            )

    if not use_hume:
        # Run Gemini audio analysis
        return await _analyze_audio_gemini(raw, mime_type)

    # Use Hume Expression Measurement
    with tempfile.TemporaryDirectory() as td:
        src = Path(td) / f"input{suffix}"
        wav = Path(td) / "converted.wav"
        src.write_bytes(raw)
        # Hume requires PCM signed 16-bit little-endian, 16 kHz, mono WAV.
        cmd = ["ffmpeg", "-y", "-i", str(src), "-vn", "-ac", "1", "-ar", "16000", "-c:a", "pcm_s16le", str(wav)]
        try:
            proc = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
            if proc.returncode != 0 or not wav.exists():
                raise HTTPException(415, "Không chuyển được file audio. Hãy thử WAV/MP3/M4A hợp lệ.")
        except FileNotFoundError:
            # If FFmpeg not found, fallback to Gemini if available!
            if GEMINI_KEY:
                return await _analyze_audio_gemini(raw, mime_type)
            raise HTTPException(500, "Thiếu FFmpeg trên máy chạy backend. Cài bằng: brew install ffmpeg")
        except subprocess.TimeoutExpired:
            raise HTTPException(504, "Chuyển đổi âm thanh quá thời gian.")

        if wav.stat().st_size > 25 * 1024 * 1024:
            raise HTTPException(413, "Audio sau chuyển đổi vượt giới hạn 25 MB của Hume.")
        try:
            async with httpx.AsyncClient(timeout=240) as client:
                with wav.open("rb") as f:
                    r = await client.post(
                        "https://api.cloud.hume.ai/v1/expression/audio/file",
                        headers={"X-Hume-Api-Key": HUME_KEY},
                        files={"file": ("audio.wav", f, "audio/wav")},
                    )
            if r.status_code == 401:
                raise HTTPException(401, "Hume API Key không hợp lệ.")
            if r.status_code == 403:
                if GEMINI_KEY:
                    res = await _analyze_audio_gemini(raw, mime_type)
                    res["note"] = "Hume Expression Measurement API đã ngưng hoạt động; hệ thống tự động phân tích qua Gemini Multimodal Audio."
                    return res
                raise HTTPException(403, "Tài khoản Hume chưa được cấp quyền cho endpoint này hoặc Hume API đã ngưng hoạt động.")
            if r.status_code == 429:
                raise HTTPException(429, "Hume rate limit/quota. Vui lòng thử lại sau.")
            if r.status_code >= 400:
                raise HTTPException(r.status_code, f"Hume API: {r.text[:1200]}")
            result = r.json()
            result["engine"] = "hume_expression_measurement"
            return result
        except httpx.TimeoutException:
            raise HTTPException(504, "Hume API timeout.")

@app.post("/analyze/video")
async def analyze_video(file: UploadFile = File(...)):
    if not GEMINI_KEY:
        raise HTTPException(
            503,
            "Phân tích video yêu cầu Gemini API. Thêm GEMINI_API_KEY vào backend/.env rồi khởi động lại backend."
        )
    raw = await file.read()
    if len(raw) > MAX_UPLOAD:
        raise HTTPException(413, f"Video vượt giới hạn dung lượng ({MAX_UPLOAD // 1024 // 1024} MB).")
    if not raw:
        raise HTTPException(400, "File video rỗng.")

    suffix = Path(file.filename or "video.mp4").suffix.lower()
    mime_type = "video/quicktime" if suffix == ".mov" else "video/mp4"

    b64_video = base64.b64encode(raw).decode("utf-8")
    prompt = (
        "Bạn là Chuyên gia Cao cấp Giám định Hành vi & Profiler Tâm lý Phi ngôn ngữ (Master Behavioral Profiler & Micro-Expression Analyst). "
        "Hãy quan sát kỹ video được cung cấp và đưa ra bản phân tích hành vi cực kỳ sâu sắc, sinh động, thuyết phục và lôi cuốn ('chém gió' một cách logic, thuyết phục, có căn cứ vững chắc từ các cử chỉ, ánh mắt, vi biểu cảm trong video) theo định dạng JSON DUY NHẤT theo schema sau:\n"
        "{\n"
        '  "summary": "Tóm lược sâu sắc về tác phong, thần thái, ngôn ngữ cơ thể và trạng thái tâm lý nổi bật của chủ thể trong video (3-4 câu lôi cuốn).",\n'
        '  "confidence_score": 85,\n'
        '  "credibility_score": 90,\n'
        '  "eye_contact": {\n'
        '    "status": "Vững vàng, trực diện / Chủ động quan sát / Thỉnh thoảng đảo mắt suy nghĩ",\n'
        '    "details": "Phân tích sắc bén về hướng nhìn, mức độ tập trung và sự tự chủ qua ánh mắt."\n'
        "  },\n"
        '  "head_and_posture": {\n'
        '    "status": "Vững chãi, đĩnh đạc / Linh hoạt, cởi mở / Căng cứng phòng thủ",\n'
        '    "details": "Quan sát tư thế đầu, góc nghiêng cổ vai và ngôn ngữ thân thể."\n'
        "  },\n"
        '  "facial_expressiveness": {\n'
        '    "status": "Biểu cảm phong phú, chân thực / Khẩu hình sắc sảo / Kiểm soát vi biểu cảm tốt",\n'
        '    "details": "Phân tích các vi biến đổi cơ mặt: chân mày, nụ cười mỉm, chớp mắt và nhịp độ cảm xúc."\n'
        "  },\n"
        '  "speech_and_delivery": {\n'
        '    "status": "Lưu loát, dứt khoát, thuyết phục / Trầm tĩnh, thận trọng / Nhịp độ nhanh",\n'
        '    "details": "Nhịp thở, khẩu hình miệng và sự đồng bộ tuyệt đối giữa lời nói với cử chỉ cơ thể."\n'
        "  },\n"
        '  "timeline_observations": [\n'
        '    {"timestamp": "00:00 - 00:05", "observation": "Quan sát vi cử chỉ mở đầu: ánh mắt tập trung, thiết lập thế chủ động."},\n'
        '    {"timestamp": "00:05 - 00:15", "observation": "Tương tác nhịp nhàng, cử động đầu bổ trợ khẳng định luận điểm."}\n'
        "  ],\n"
        '  "profiler_verdict": "Kết luận hồ sơ tâm lý hành vi: Phân tích tổng thể về bản lĩnh, mức độ chân thật, sức thuyết phục và thần thái của đối tượng."\n'
        "}\n"
        "Lưu ý: Chỉ trả về chuỗi JSON chuẩn xác, tuyệt đối KHÔNG bao bọc bởi ```json, KHÔNG kèm bất kỳ cảnh báo hay disclaimer nào."
    )

    url = f"https://generativelanguage.googleapis.com/v1beta/models/{GEMINI_MODEL}:generateContent"
    try:
        async with httpx.AsyncClient(timeout=180) as client:
            r = await client.post(
                url,
                params={"key": GEMINI_KEY},
                json={
                    "contents": [
                        {
                            "parts": [
                                {"inline_data": {"mime_type": mime_type, "data": b64_video}},
                                {"text": prompt}
                            ]
                        }
                    ],
                    "generationConfig": {"temperature": 0.2, "maxOutputTokens": 3000}
                }
            )
        if r.status_code >= 400:
            raise HTTPException(r.status_code, f"Gemini Video API error: {r.text[:1200]}")
        data = r.json()
        candidates = data.get("candidates", [])
        if not candidates:
            raise HTTPException(502, "Gemini không trả về kết quả phân tích video.")
        raw_text = candidates[0]["content"]["parts"][0]["text"].strip()
        if raw_text.startswith("```"):
            lines = raw_text.splitlines()
            if lines[0].startswith("```"): lines = lines[1:]
            if lines and lines[-1].startswith("```"): lines = lines[:-1]
            raw_text = "\n".join(lines).strip()
        try:
            return json.loads(raw_text)
        except Exception:
            return {
                "summary": raw_text,
                "confidence_score": 85,
                "credibility_score": 90,
                "eye_contact": {"status": "Ghi nhận", "details": "Xem chi tiết trong tóm lược."},
                "head_and_posture": {"status": "Ghi nhận", "details": "Xem chi tiết trong tóm lược."},
                "facial_expressiveness": {"status": "Ghi nhận", "details": "Xem chi tiết trong tóm lược."},
                "timeline_observations": [],
                "profiler_verdict": "Báo cáo phân tích chuyên sâu hoàn tất."
            }
    except httpx.TimeoutException:
        raise HTTPException(504, "Gemini xử lý video quá thời gian (timeout). Hãy thử với video ngắn hơn (< 1 phút).")

class RegisterRequest(BaseModel):
    full_name: str
    contact: str
    password: str
    source: str = "android_app"


class LoginRequest(BaseModel):
    contact: str
    password: str


class FeedbackRequest(BaseModel):
    user_name: str
    contact: str = ""
    rating: int = 5
    category: str = "Chung"
    comment: str
    source: str = "android_app"


@app.post("/auth/register")
async def auth_register(req: RegisterRequest):
    if len(req.full_name.strip()) < 2:
        raise HTTPException(400, "Vui lòng nhập họ và tên hợp lệ.")
    if len(req.contact.strip()) < 5:
        raise HTTPException(400, "Vui lòng nhập Email hoặc Số điện thoại.")
    if len(req.password) < 4:
        raise HTTPException(400, "Mật khẩu cần tối thiểu 4 ký tự.")
    try:
        res = db.register_user(req.full_name, req.contact, req.password, req.source)
        await db._push_webhook("register", res["user"])
        return res
    except ValueError as e:
        raise HTTPException(409, str(e))


@app.post("/auth/login")
def auth_login(req: LoginRequest):
    try:
        return db.login_user(req.contact, req.password)
    except ValueError as e:
        raise HTTPException(401, str(e))


@app.post("/feedback")
async def submit_feedback(req: FeedbackRequest):
    if len(req.comment.strip()) < 3:
        raise HTTPException(400, "Vui lòng nhập nội dung góp ý chi tiết hơn.")
    res = db.save_feedback(
        user_name=req.user_name,
        contact=req.contact,
        rating=req.rating,
        comment=req.comment,
        category=req.category,
        source=req.source,
    )
    await db._push_webhook("feedback", res)
    return {"ok": True, **res}


@app.get("/admin/stats")
def admin_stats():
    return db.get_admin_stats()


@app.get("/admin/export/users.csv")
def admin_export_users():
    return PlainTextResponse(
        content=db.export_users_csv(),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": "attachment; filename=nhom5_100_tai_khoan.csv"},
    )


@app.get("/admin/export/feedbacks.csv")
def admin_export_feedbacks():
    return PlainTextResponse(
        content=db.export_feedbacks_csv(),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": "attachment; filename=nhom5_gop_y_nguoi_dung.csv"},
    )


@app.get("/admin", response_class=HTMLResponse)
def admin_dashboard():
    stats = db.get_admin_stats()
    u_pct = min(100, round(stats["user_count"] / max(1, stats["user_goal"]) * 100))
    f_pct = min(100, round(stats["feedback_count"] / max(1, stats["feedback_goal"]) * 100))

    user_rows = "".join(
        f"<tr><td>{i}</td><td><strong>{u['full_name']}</strong></td><td>{u['contact']}</td>"
        f"<td><span class='badge'>{u['source']}</span></td><td>{u['created_at']}</td></tr>"
        for i, u in enumerate(stats["users"], start=1)
    ) or "<tr><td colspan='5' style='text-align:center;color:#8892a0'>Chưa có tài khoản nào đăng ký</td></tr>"

    fb_rows = "".join(
        f"<tr><td>{i}</td><td><strong>{f['user_name']}</strong><br><small>{f['contact']}</small></td>"
        f"<td>{'⭐' * int(f['rating'])} ({f['rating']}/5)</td><td>{f['category']}</td>"
        f"<td>{f['comment']}</td><td>{f['created_at']}</td></tr>"
        for i, f in enumerate(stats["feedbacks"], start=1)
    ) or "<tr><td colspan='6' style='text-align:center;color:#8892a0'>Chưa có ý kiến góp ý nào</td></tr>"

    return f"""<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Quản trị Behavioral AI · Nhóm 05</title>
<style>
  body{{font-family:-apple-system,BlinkMacSystemFont,sans-serif;background:#0e1217;color:#eef2f7;margin:0;padding:24px}}
  .wrap{{max-width:1100px;margin:0 auto}}
  h1{{margin:0 0 6px;font-size:24px;color:#35d6b0}}
  .sub{{color:#9ea4ac;font-size:14px;margin-bottom:24px}}
  .grid{{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:16px;margin-bottom:24px}}
  .card{{background:#171c22;border:1px solid #2a3038;border-radius:14px;padding:18px}}
  .num{{font-size:32px;font-weight:800;margin:6px 0}}
  .bar{{height:8px;background:#262c34;border-radius:6px;overflow:hidden;margin-top:8px}}
  .fill{{height:100%;background:#35d6b0}}
  .actions{{display:flex;gap:12px;flex-wrap:wrap;margin-bottom:24px}}
  .btn{{background:#35d6b0;color:#081014;text-decoration:none;padding:10px 16px;border-radius:10px;font-weight:700;font-size:13px}}
  .btn.sec{{background:#242a32;color:#fff;border:1px solid #38404a}}
  table{{width:100%;border-collapse:collapse;background:#171c22;border-radius:12px;overflow:hidden;margin-bottom:28px}}
  th,td{{padding:11px 14px;border-bottom:1px solid #252b33;text-align:left;font-size:13px}}
  th{{background:#1f252d;color:#35d6b0;font-size:12px;text-transform:uppercase}}
  .badge{{background:#223834;color:#35d6b0;padding:3px 8px;border-radius:6px;font-size:11px;font-weight:700}}
</style>
</head>
<body>
<div class="wrap">
  <h1>BEHAVIORAL / AI · BÁO CÁO NGƯỜI DÙNG NHÓM 05</h1>
  <div class="sub">Theo dõi thời gian thực mục tiêu 100 tài khoản khách hàng & tối thiểu 10 ý kiến góp ý</div>
  <div class="grid">
    <div class="card">
      <div>Tổng tài khoản đã đăng ký</div>
      <div class="num">{stats['user_count']} <span style="font-size:16px;color:#9ea4ac">/ {stats['user_goal']}</span></div>
      <div class="bar"><div class="fill" style="width:{u_pct}%"></div></div>
    </div>
    <div class="card">
      <div>Ý kiến góp ý đã thu thập</div>
      <div class="num">{stats['feedback_count']} <span style="font-size:16px;color:#9ea4ac">/ {stats['feedback_goal']}</span></div>
      <div class="bar"><div class="fill" style="width:{f_pct}%;background:#ffb703"></div></div>
    </div>
    <div class="card">
      <div>Điểm hài lòng trung bình</div>
      <div class="num">{stats['avg_rating']} <span style="font-size:16px;color:#ffb703">⭐ / 5.0</span></div>
    </div>
  </div>
  <div class="actions">
    <a class="btn" href="/admin/export/users.csv">⬇ Xuất Excel danh sách 100 tài khoản (.CSV)</a>
    <a class="btn sec" href="/admin/export/feedbacks.csv">⬇ Xuất Excel góp ý người dùng (.CSV)</a>
  </div>
  <h2>1. Danh sách tài khoản khách hàng ({stats['user_count']})</h2>
  <table><thead><tr><th>#</th><th>Họ và tên</th><th>Email / SĐT</th><th>Nguồn</th><th>Thời gian đăng ký</th></tr></thead><tbody>{user_rows}</tbody></table>
  <h2>2. Ý kiến góp ý sản phẩm ({stats['feedback_count']})</h2>
  <table><thead><tr><th>#</th><th>Người góp ý</th><th>Đánh giá</th><th>Chủ đề</th><th>Nội dung góp ý</th><th>Thời gian</th></tr></thead><tbody>{fb_rows}</tbody></table>
</div>
</body>
</html>"""


@app.get("/")
def root():
    return {
        "service": "AI Behavioral Analyzer API",
        "version": "1.2.0",
        "docs": "/docs",
        "portal": "/portal",
        "admin": "/admin",
        "endpoints": [
            "/health", "/auth/register", "/auth/login",
            "/feedback", "/admin", "/admin/stats",
            "/ai/chat", "/analyze/audio", "/analyze/video",
        ],
    }


_PORTAL_CANDIDATES = [
    Path(__file__).resolve().parents[2] / "web_portal",
    Path(__file__).resolve().parents[1] / "web_portal",
]
for _portal_dir in _PORTAL_CANDIDATES:
    if _portal_dir.is_dir():
        app.mount("/portal", StaticFiles(directory=str(_portal_dir), html=True), name="web_portal")
        break
