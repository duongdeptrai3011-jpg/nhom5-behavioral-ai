from __future__ import annotations

import csv
import hashlib
import hmac
import io
import os
import secrets
import sqlite3
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

import httpx

DATA_DIR = Path(os.getenv("DATA_DIR", str(Path(__file__).resolve().parent.parent / "data")))
DATA_DIR.mkdir(parents=True, exist_ok=True)
DB_PATH = DATA_DIR / "behavioral_ai.db"
GOOGLE_SHEET_WEBHOOK = os.getenv("GOOGLE_SHEET_WEBHOOK", "").strip()

_RAW_DB_URL = os.getenv("DATABASE_URL", "").strip()
if _RAW_DB_URL.startswith("postgres://"):
    _RAW_DB_URL = "postgresql://" + _RAW_DB_URL[len("postgres://") :]
DATABASE_URL = _RAW_DB_URL
USE_POSTGRES = bool(DATABASE_URL)


def _utc_now() -> str:
    return datetime.now(timezone.utc).astimezone().strftime("%Y-%m-%d %H:%M:%S")


def _connect():
    if USE_POSTGRES:
        import psycopg
        from psycopg.rows import dict_row

        return psycopg.connect(DATABASE_URL, row_factory=dict_row)
    conn = sqlite3.connect(str(DB_PATH), check_same_thread=False)
    conn.row_factory = sqlite3.Row
    return conn


def _q(sql: str) -> str:
    return sql.replace("?", "%s") if USE_POSTGRES else sql


def init_db() -> None:
    id_col = "SERIAL PRIMARY KEY" if USE_POSTGRES else "INTEGER PRIMARY KEY AUTOINCREMENT"
    with _connect() as conn:
        conn.execute(
            f"""
            CREATE TABLE IF NOT EXISTS users (
                id {id_col},
                full_name TEXT NOT NULL,
                contact TEXT NOT NULL UNIQUE,
                password_hash TEXT NOT NULL,
                token TEXT NOT NULL,
                source TEXT NOT NULL DEFAULT 'android_app',
                created_at TEXT NOT NULL,
                last_login_at TEXT NOT NULL
            )
            """
        )
        conn.execute(
            f"""
            CREATE TABLE IF NOT EXISTS feedbacks (
                id {id_col},
                user_name TEXT NOT NULL,
                contact TEXT NOT NULL,
                rating INTEGER NOT NULL,
                category TEXT NOT NULL DEFAULT 'Chung',
                comment TEXT NOT NULL,
                source TEXT NOT NULL DEFAULT 'android_app',
                created_at TEXT NOT NULL
            )
            """
        )
        conn.commit()


def _hash_password(password: str, salt: Optional[str] = None) -> str:
    s = salt or secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), s.encode("utf-8"), 100_000).hex()
    return f"{s}${digest}"


def _verify_password(password: str, stored: str) -> bool:
    try:
        salt, expected = stored.split("$", 1)
        actual = _hash_password(password, salt).split("$", 1)[1]
        return hmac.compare_digest(actual, expected)
    except Exception:
        return False


async def _push_webhook(event_type: str, payload: Dict[str, Any]) -> None:
    if not GOOGLE_SHEET_WEBHOOK:
        return
    try:
        async with httpx.AsyncClient(timeout=8) as client:
            await client.post(GOOGLE_SHEET_WEBHOOK, json={"event": event_type, **payload})
    except Exception:
        pass


def register_user(full_name: str, contact: str, password: str, source: str = "android_app") -> Dict[str, Any]:
    norm_contact = contact.strip().lower()
    now = _utc_now()
    pwd_hash = _hash_password(password)
    token = secrets.token_urlsafe(24)

    with _connect() as conn:
        existing = conn.execute(_q("SELECT id FROM users WHERE contact = ?"), (norm_contact,)).fetchone()
        if existing:
            raise ValueError("Email hoặc Số điện thoại này đã được đăng ký.")
        if USE_POSTGRES:
            row = conn.execute(
                """
                INSERT INTO users (full_name, contact, password_hash, token, source, created_at, last_login_at)
                VALUES (%s, %s, %s, %s, %s, %s, %s)
                RETURNING id
                """,
                (full_name.strip(), norm_contact, pwd_hash, token, source, now, now),
            ).fetchone()
            uid = row["id"]
        else:
            cur = conn.execute(
                """
                INSERT INTO users (full_name, contact, password_hash, token, source, created_at, last_login_at)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """,
                (full_name.strip(), norm_contact, pwd_hash, token, source, now, now),
            )
            uid = cur.lastrowid
        conn.commit()
        return {
            "token": token,
            "user": {
                "id": uid,
                "full_name": full_name.strip(),
                "contact": norm_contact,
                "source": source,
                "created_at": now,
            },
        }


def login_user(contact: str, password: str) -> Dict[str, Any]:
    norm_contact = contact.strip().lower()
    now = _utc_now()
    with _connect() as conn:
        row = conn.execute(_q("SELECT * FROM users WHERE contact = ?"), (norm_contact,)).fetchone()
        if not row or not _verify_password(password, row["password_hash"]):
            raise ValueError("Sai thông tin đăng nhập hoặc mật khẩu.")
        token = secrets.token_urlsafe(24)
        conn.execute(
            _q("UPDATE users SET token = ?, last_login_at = ? WHERE id = ?"),
            (token, now, row["id"]),
        )
        conn.commit()
        return {
            "token": token,
            "user": {
                "id": row["id"],
                "full_name": row["full_name"],
                "contact": row["contact"],
                "source": row["source"],
                "created_at": row["created_at"],
            },
        }


def save_feedback(
    user_name: str,
    contact: str,
    rating: int,
    comment: str,
    category: str = "Chung",
    source: str = "android_app",
) -> Dict[str, Any]:
    now = _utc_now()
    clean_rating = max(1, min(5, int(rating)))
    clean_name = user_name.strip() or "Người dùng ẩn danh"
    clean_cat = category.strip() or "Chung"
    with _connect() as conn:
        if USE_POSTGRES:
            row = conn.execute(
                """
                INSERT INTO feedbacks (user_name, contact, rating, category, comment, source, created_at)
                VALUES (%s, %s, %s, %s, %s, %s, %s)
                RETURNING id
                """,
                (clean_name, contact.strip(), clean_rating, clean_cat, comment.strip(), source, now),
            ).fetchone()
            fid = row["id"]
        else:
            cur = conn.execute(
                """
                INSERT INTO feedbacks (user_name, contact, rating, category, comment, source, created_at)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """,
                (clean_name, contact.strip(), clean_rating, clean_cat, comment.strip(), source, now),
            )
            fid = cur.lastrowid
        conn.commit()
        cnt_row = conn.execute("SELECT COUNT(*) AS cnt FROM feedbacks").fetchone()
        total = cnt_row["cnt"]
        return {
            "id": fid,
            "user_name": clean_name,
            "contact": contact.strip(),
            "rating": clean_rating,
            "category": clean_cat,
            "comment": comment.strip(),
            "source": source,
            "created_at": now,
            "total_feedbacks": total,
        }


def get_admin_stats() -> Dict[str, Any]:
    with _connect() as conn:
        users = [
            dict(r)
            for r in conn.execute(
                "SELECT id, full_name, contact, source, created_at, last_login_at FROM users ORDER BY id DESC"
            ).fetchall()
        ]
        feedbacks = [
            dict(r)
            for r in conn.execute(
                "SELECT id, user_name, contact, rating, category, comment, source, created_at FROM feedbacks ORDER BY id DESC"
            ).fetchall()
        ]
    avg_rating = round(sum(f["rating"] for f in feedbacks) / len(feedbacks), 2) if feedbacks else 0.0
    return {
        "user_count": len(users),
        "user_goal": 100,
        "feedback_count": len(feedbacks),
        "feedback_goal": 10,
        "avg_rating": avg_rating,
        "users": users,
        "feedbacks": feedbacks,
    }


def export_users_csv() -> str:
    stats = get_admin_stats()
    buf = io.StringIO()
    buf.write("\ufeff")  # UTF-8 BOM for Excel Vietnamese display
    writer = csv.writer(buf)
    writer.writerow(["STT", "ID", "Họ và tên", "Email / SĐT", "Nguồn", "Ngày đăng ký", "Đăng nhập gần nhất"])
    for idx, u in enumerate(reversed(stats["users"]), start=1):
        writer.writerow([idx, u["id"], u["full_name"], u["contact"], u["source"], u["created_at"], u["last_login_at"]])
    return buf.getvalue()


def export_feedbacks_csv() -> str:
    stats = get_admin_stats()
    buf = io.StringIO()
    buf.write("\ufeff")
    writer = csv.writer(buf)
    writer.writerow(["STT", "Họ và tên", "Email / SĐT", "Đánh giá (sao)", "Chủ đề", "Ý kiến góp ý", "Nguồn", "Thời gian"])
    for idx, f in enumerate(reversed(stats["feedbacks"]), start=1):
        writer.writerow([idx, f["user_name"], f["contact"], f["rating"], f["category"], f["comment"], f["source"], f["created_at"]])
    return buf.getvalue()
