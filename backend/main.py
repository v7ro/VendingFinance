"""Backend «ВендингФинанс» (FastAPI + SQLite).

Задачи (раздел 5.4 ТЗ):
  * авторизация приложения через JWT (короткий access + refresh);
  * хранение банковских токенов в зашифрованном виде (AES-256-GCM);
  * проксирование запросов к Bank API (здесь — mock-банк);
  * маппинг TID -> machine_id;
  * кэширование банковских транзакций;
  * идемпотентная синхронизация.

Запуск:  uvicorn main:app --host 0.0.0.0 --port 8000
Настройки через переменные окружения: DB_PATH, JWT_SECRET, TOKEN_KEY (64 hex),
PUBLIC_URL (внешний адрес сервера за прокси).
"""
import base64
import hashlib
import hmac
import html
import os
import random
import secrets
import sqlite3
import time
from contextlib import asynccontextmanager, contextmanager
from datetime import datetime, timedelta, timezone

import jwt
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.responses import HTMLResponse
from pydantic import BaseModel, Field

ACCESS_MINUTES = 15
REFRESH_DAYS = 30
STATE_TTL_SECONDS = 600


# ---------------------------------------------------------------- настройки

def db_path() -> str:
    return os.environ.get("DB_PATH", "backend.db")


def jwt_secret() -> str:
    # В продакшне обязательно задайте JWT_SECRET.
    return os.environ.get("JWT_SECRET", "dev-secret-change-me-0123456789abcdef")


def token_key() -> bytes:
    """Ключ AES-256 для шифрования банковских токенов (32 байта)."""
    raw = os.environ.get("TOKEN_KEY")
    if raw:
        key = bytes.fromhex(raw)
        if len(key) != 32:
            raise RuntimeError("TOKEN_KEY должен содержать 64 hex-символа")
        return key
    return hashlib.sha256(b"dev-token-key-change-me").digest()


# --------------------------------------------------------------------- база

@contextmanager
def get_db():
    conn = sqlite3.connect(db_path())
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


def init_db() -> None:
    with get_db() as conn:
        conn.executescript(
            """
            CREATE TABLE IF NOT EXISTS users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                username TEXT NOT NULL UNIQUE,
                password_hash TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS bank_accounts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id),
                bank_name TEXT NOT NULL,
                access_token_encrypted TEXT NOT NULL,
                refresh_token_encrypted TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS bank_transactions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                external_id TEXT NOT NULL UNIQUE,
                bank_account_id INTEGER NOT NULL REFERENCES bank_accounts(id),
                terminal_id TEXT NOT NULL,
                amount INTEGER NOT NULL,
                operation_date TEXT NOT NULL,
                description TEXT,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS machine_terminal_mapping (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id),
                machine_id INTEGER NOT NULL,
                terminal_id TEXT NOT NULL UNIQUE,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS refresh_tokens (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id),
                token_hash TEXT NOT NULL UNIQUE,
                expires_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS oauth_states (
                state TEXT PRIMARY KEY,
                user_id INTEGER NOT NULL REFERENCES users(id),
                created_at REAL NOT NULL
            );
            """
        )


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


# ------------------------------------------------------------- безопасность

def hash_password(password: str) -> str:
    salt = secrets.token_bytes(16)
    dk = hashlib.pbkdf2_hmac("sha256", password.encode(), salt, 200_000)
    return f"{salt.hex()}${dk.hex()}"


def verify_password(password: str, stored: str) -> bool:
    salt_hex, hash_hex = stored.split("$")
    dk = hashlib.pbkdf2_hmac(
        "sha256", password.encode(), bytes.fromhex(salt_hex), 200_000
    )
    return hmac.compare_digest(dk.hex(), hash_hex)


def sha256_hex(value: str) -> str:
    return hashlib.sha256(value.encode()).hexdigest()


def encrypt(text: str) -> str:
    nonce = os.urandom(12)
    ct = AESGCM(token_key()).encrypt(nonce, text.encode(), None)
    return base64.b64encode(nonce + ct).decode()


def decrypt(blob: str) -> str:
    raw = base64.b64decode(blob)
    return AESGCM(token_key()).decrypt(raw[:12], raw[12:], None).decode()


def make_tokens(conn: sqlite3.Connection, user_id: int) -> dict:
    now = datetime.now(timezone.utc)
    access = jwt.encode(
        {
            "sub": str(user_id),
            "type": "access",
            "iat": now,
            "exp": now + timedelta(minutes=ACCESS_MINUTES),
        },
        jwt_secret(),
        algorithm="HS256",
    )
    refresh = secrets.token_urlsafe(48)
    conn.execute(
        "INSERT INTO refresh_tokens(user_id, token_hash, expires_at) VALUES (?,?,?)",
        (user_id, sha256_hex(refresh),
         (now + timedelta(days=REFRESH_DAYS)).isoformat()),
    )
    return {
        "access_token": access,
        "refresh_token": refresh,
        "token_type": "bearer",
        "expires_in": ACCESS_MINUTES * 60,
    }


def current_user_id(request: Request) -> int:
    auth = request.headers.get("Authorization", "")
    if not auth.startswith("Bearer "):
        raise HTTPException(401, "Требуется авторизация")
    try:
        payload = jwt.decode(auth[7:], jwt_secret(), algorithms=["HS256"])
    except jwt.PyJWTError:
        raise HTTPException(401, "Токен недействителен или просрочен")
    if payload.get("type") != "access":
        raise HTTPException(401, "Неверный тип токена")
    return int(payload["sub"])


# ---------------------------------------------------------------- mock-банк

class MockBank:
    """Имитация Open API банка: OAuth + список транзакций с Terminal ID.

    Данные детерминированы: одни и те же external_id при каждом запросе,
    поэтому повторная синхронизация не должна создавать дубликатов.
    """

    name = "Mock Bank"
    TERMINALS = ["T-1001", "T-1002", "T-1003"]
    VALID_CODE = "MOCKCODE"
    DAYS = 60

    def exchange_code(self, code: str) -> tuple[str, str]:
        if code != self.VALID_CODE:
            raise ValueError("invalid code")
        return (
            "mock-access-" + secrets.token_hex(8),
            "mock-refresh-" + secrets.token_hex(8),
        )

    def revoke(self, access_token: str) -> None:
        return None

    def transactions(self, access_token: str, now: datetime | None = None):
        if not access_token.startswith("mock-access-"):
            raise PermissionError("invalid token")
        now = now or datetime.now(timezone.utc)
        result = []
        for offset in range(self.DAYS, -1, -1):
            day = (now - timedelta(days=offset)).date()
            for tid in self.TERMINALS:
                rng = random.Random(f"{tid}-{day.isoformat()}")
                for i in range(rng.randint(2, 8)):
                    minutes = rng.randint(8 * 60, 21 * 60)
                    refund = rng.random() < 0.03
                    amount = rng.choice([15000, 20000, 25000, 30000, 35000, 40000])
                    when = datetime(day.year, day.month, day.day,
                                    tzinfo=timezone.utc) + timedelta(minutes=minutes)
                    if when > now:
                        continue
                    result.append({
                        "external_id": f"{tid}-{day:%Y%m%d}-{i}",
                        "terminal_id": tid,
                        "amount": -amount if refund else amount,  # копейки
                        "operation_date": when.isoformat(),
                        "description": "Возврат" if refund else "Оплата картой",
                    })
        return result


BANK = MockBank()


def get_bank() -> MockBank:
    return BANK


# ----------------------------------------------------------------- приложение

@asynccontextmanager
async def lifespan(_: FastAPI):
    init_db()
    yield


app = FastAPI(title="ВендингФинанс backend", lifespan=lifespan)


class Credentials(BaseModel):
    username: str = Field(min_length=3, max_length=64)
    password: str = Field(min_length=8, max_length=128)


class RefreshBody(BaseModel):
    refresh_token: str


class Mapping(BaseModel):
    terminal_id: str
    machine_id: int


class SyncBody(BaseModel):
    mappings: list[Mapping] = []


@app.get("/health")
def health():
    return {"status": "ok"}


# ------------------------------------------------------------------ авторизация

@app.post("/auth/register")
def register(c: Credentials):
    with get_db() as conn:
        try:
            cur = conn.execute(
                "INSERT INTO users(username, password_hash, created_at) VALUES (?,?,?)",
                (c.username, hash_password(c.password), now_iso()),
            )
        except sqlite3.IntegrityError:
            raise HTTPException(409, "Пользователь уже существует")
        return make_tokens(conn, cur.lastrowid)


@app.post("/auth/login")
def login(c: Credentials):
    with get_db() as conn:
        row = conn.execute(
            "SELECT id, password_hash FROM users WHERE username = ?", (c.username,)
        ).fetchone()
        if row is None or not verify_password(c.password, row["password_hash"]):
            raise HTTPException(401, "Неверный логин или пароль")
        return make_tokens(conn, row["id"])


@app.post("/auth/refresh")
def refresh(body: RefreshBody):
    with get_db() as conn:
        row = conn.execute(
            "SELECT id, user_id, expires_at FROM refresh_tokens WHERE token_hash = ?",
            (sha256_hex(body.refresh_token),),
        ).fetchone()
        if row is None or datetime.fromisoformat(row["expires_at"]) < datetime.now(timezone.utc):
            raise HTTPException(401, "Refresh-токен недействителен")
        # ротация: старый refresh-токен больше не действует
        conn.execute("DELETE FROM refresh_tokens WHERE id = ?", (row["id"],))
        return make_tokens(conn, row["user_id"])


# ------------------------------------------------------------------------- банк

@app.post("/bank/oauth/start")
def oauth_start(request: Request, user_id: int = Depends(current_user_id)):
    state = secrets.token_urlsafe(24)
    with get_db() as conn:
        conn.execute("DELETE FROM oauth_states WHERE created_at < ?",
                     (time.time() - STATE_TTL_SECONDS,))
        conn.execute(
            "INSERT INTO oauth_states(state, user_id, created_at) VALUES (?,?,?)",
            (state, user_id, time.time()),
        )
    base = os.environ.get("PUBLIC_URL") or str(request.base_url)
    return {"url": f"{base.rstrip('/')}/mock-bank/oauth/authorize?state={state}"}


@app.get("/mock-bank/oauth/authorize", response_class=HTMLResponse)
def mock_authorize(state: str):
    """Страница «банка» с запросом разрешения (имитация OAuth consent)."""
    s = html.escape(state)
    return f"""<!doctype html><html lang="ru"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Mock Bank</title></head>
<body style="font-family:sans-serif;padding:24px;text-align:center">
<h2>Mock Bank</h2>
<p>Приложение «ВендингФинанс» запрашивает доступ к выписке по эквайрингу.</p>
<p><a href="/bank/oauth/callback?state={s}&code={BANK.VALID_CODE}"
 style="display:inline-block;padding:14px 28px;background:#6D4C41;color:#fff;
 border-radius:12px;text-decoration:none">Разрешить доступ</a></p>
</body></html>"""


@app.get("/bank/oauth/callback", response_class=HTMLResponse)
def oauth_callback(state: str, code: str):
    with get_db() as conn:
        row = conn.execute(
            "SELECT user_id, created_at FROM oauth_states WHERE state = ?", (state,)
        ).fetchone()
        if row is None or time.time() - row["created_at"] > STATE_TTL_SECONDS:
            raise HTTPException(400, "Ссылка подключения устарела")
        conn.execute("DELETE FROM oauth_states WHERE state = ?", (state,))
        try:
            access, refresh_token = get_bank().exchange_code(code)
        except ValueError:
            raise HTTPException(400, "Банк отклонил код авторизации")
        _drop_account(conn, row["user_id"])
        conn.execute(
            """INSERT INTO bank_accounts(user_id, bank_name, access_token_encrypted,
               refresh_token_encrypted, created_at) VALUES (?,?,?,?,?)""",
            (row["user_id"], get_bank().name, encrypt(access),
             encrypt(refresh_token), now_iso()),
        )
    return """<!doctype html><html lang="ru"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"></head>
<body style="font-family:sans-serif;padding:24px;text-align:center">
<h2>Банк подключён</h2><p>Можно вернуться в приложение.</p></body></html>"""


def _drop_account(conn: sqlite3.Connection, user_id: int) -> None:
    acc = conn.execute(
        "SELECT id FROM bank_accounts WHERE user_id = ?", (user_id,)
    ).fetchone()
    if acc:
        conn.execute("DELETE FROM bank_transactions WHERE bank_account_id = ?",
                     (acc["id"],))
        conn.execute("DELETE FROM bank_accounts WHERE id = ?", (acc["id"],))


@app.get("/bank/status")
def bank_status(user_id: int = Depends(current_user_id)):
    with get_db() as conn:
        row = conn.execute(
            "SELECT id FROM bank_accounts WHERE user_id = ?", (user_id,)
        ).fetchone()
    return {"connected": row is not None}


@app.delete("/bank/account")
def bank_disconnect(user_id: int = Depends(current_user_id)):
    """Отзыв токена и удаление банковского счёта (FEAT-06-02)."""
    with get_db() as conn:
        acc = conn.execute(
            "SELECT access_token_encrypted FROM bank_accounts WHERE user_id = ?",
            (user_id,),
        ).fetchone()
        if acc:
            get_bank().revoke(decrypt(acc["access_token_encrypted"]))
            _drop_account(conn, user_id)
    return {"ok": True}


# ------------------------------------------------------------- синхронизация

@app.post("/sync")
def sync(body: SyncBody, user_id: int = Depends(current_user_id)):
    """Забирает транзакции из банка, кэширует их (без дублей по external_id)
    и возвращает с привязкой Terminal ID -> machine_id."""
    with get_db() as conn:
        acc = conn.execute(
            "SELECT id, access_token_encrypted FROM bank_accounts WHERE user_id = ?",
            (user_id,),
        ).fetchone()
        if acc is None:
            raise HTTPException(409, "Банк не подключён")

        conn.execute("DELETE FROM machine_terminal_mapping WHERE user_id = ?",
                     (user_id,))
        for m in body.mappings:
            conn.execute(
                """INSERT OR REPLACE INTO machine_terminal_mapping
                   (user_id, machine_id, terminal_id, created_at) VALUES (?,?,?,?)""",
                (user_id, m.machine_id, m.terminal_id, now_iso()),
            )

        try:
            txs = get_bank().transactions(decrypt(acc["access_token_encrypted"]))
        except PermissionError:
            raise HTTPException(
                502, "Банк отклонил токен доступа. Подключите банк заново.")

        conn.executemany(
            """INSERT OR IGNORE INTO bank_transactions
               (external_id, bank_account_id, terminal_id, amount, operation_date,
                description, created_at) VALUES (?,?,?,?,?,?,?)""",
            [(t["external_id"], acc["id"], t["terminal_id"], t["amount"],
              t["operation_date"], t["description"], now_iso()) for t in txs],
        )

        rows = conn.execute(
            """SELECT t.external_id, t.terminal_id, t.amount, t.operation_date,
                      t.description, m.machine_id
               FROM bank_transactions t
               LEFT JOIN machine_terminal_mapping m
                 ON m.terminal_id = t.terminal_id AND m.user_id = ?
               WHERE t.bank_account_id = ?
               ORDER BY t.operation_date""",
            (user_id, acc["id"]),
        ).fetchall()

    return {"synced_at": now_iso(), "transactions": [dict(r) for r in rows]}
