from __future__ import annotations

import hashlib
import html
import io
import json
import re
import sqlite3
import time
import zipfile
from html.parser import HTMLParser
from pathlib import PurePosixPath
from typing import Any

from pydantic import BaseModel, ConfigDict, Field, field_validator

SUPPORTED_SUFFIXES = {
    ".md", ".markdown", ".txt", ".rst", ".html", ".htm", ".xml",
    ".json", ".csv", ".tsv", ".yaml", ".yml", ".toml", ".ini",
    ".py", ".js", ".ts", ".tsx", ".jsx", ".css", ".sql", ".sh",
    ".bat", ".ps1", ".log", ".env.example",
}
MAX_DOCUMENT_BYTES = 30 * 1024 * 1024
MAX_ARCHIVE_BYTES = 50 * 1024 * 1024
MAX_ARCHIVE_FILES = 250
MAX_ARCHIVE_TOTAL_UNCOMPRESSED = 60 * 1024 * 1024
MAX_CHUNKS_PER_DOCUMENT = 25000
CHUNK_CHARS = 1400
CHUNK_OVERLAP = 180


class DocumentInput(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    filename: str = Field(min_length=1, max_length=500)
    media_type: str | None = Field(default=None, max_length=200)
    source_uri: str | None = Field(default=None, max_length=2000)

    @field_validator("filename")
    @classmethod
    def safe_filename(cls, value: str) -> str:
        if "\x00" in value or value.startswith(("/", "\\")):
            raise ValueError("Invalid filename")
        if any(part == ".." for part in re.split(r"[/\\]", value)):
            raise ValueError("Path traversal is not allowed")
        return value.replace("\\", "/")


class _TextExtractor(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.parts: list[str] = []
        self._skip = 0

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        if tag.lower() in {"script", "style", "noscript", "svg"}:
            self._skip += 1
        elif tag.lower() in {"p", "div", "li", "br", "h1", "h2", "h3", "tr"}:
            self.parts.append("\n")

    def handle_endtag(self, tag: str) -> None:
        if tag.lower() in {"script", "style", "noscript", "svg"} and self._skip:
            self._skip -= 1
        elif tag.lower() in {"p", "div", "li", "br", "h1", "h2", "h3", "tr"}:
            self.parts.append("\n")

    def handle_data(self, data: str) -> None:
        if not self._skip:
            self.parts.append(data)


def init_knowledge_store(connection: sqlite3.Connection) -> None:
    connection.executescript(
        """
        CREATE TABLE IF NOT EXISTS knowledge_documents (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            filename TEXT NOT NULL,
            media_type TEXT,
            source_uri TEXT,
            sha256 TEXT NOT NULL UNIQUE,
            byte_size INTEGER NOT NULL,
            status TEXT NOT NULL DEFAULT 'indexed',
            chunk_count INTEGER NOT NULL DEFAULT 0,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL
        );
        CREATE TABLE IF NOT EXISTS knowledge_chunks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            document_id INTEGER NOT NULL REFERENCES knowledge_documents(id) ON DELETE CASCADE,
            chunk_index INTEGER NOT NULL,
            content TEXT NOT NULL,
            char_start INTEGER NOT NULL,
            char_end INTEGER NOT NULL,
            UNIQUE(document_id, chunk_index)
        );
        CREATE INDEX IF NOT EXISTS idx_knowledge_chunks_document
            ON knowledge_chunks(document_id, chunk_index);
        """
    )
    connection.execute(
        """
        CREATE VIRTUAL TABLE IF NOT EXISTS knowledge_chunks_fts
        USING fts5(content, filename, document_id UNINDEXED, chunk_id UNINDEXED,
                    tokenize='unicode61 remove_diacritics 2')
        """
    )


def _normalize_text(filename: str, raw: bytes) -> str:
    suffix = PurePosixPath(filename).suffix.lower()
    if len(raw) > MAX_DOCUMENT_BYTES:
        raise ValueError("Document exceeds 30 MiB limit")
    if suffix not in SUPPORTED_SUFFIXES:
        raise ValueError(f"Unsupported document type: {suffix or '(no extension)'}")
    text = raw.decode("utf-8-sig", errors="strict")
    if suffix in {".html", ".htm", ".xml"}:
        parser = _TextExtractor()
        parser.feed(text)
        text = "\n".join(parser.parts)
    elif suffix == ".json":
        parsed = json.loads(text)
        text = json.dumps(parsed, ensure_ascii=False, indent=2)
    text = html.unescape(text).replace("\r\n", "\n").replace("\r", "\n")
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text.strip()


def _split_chunks(text: str) -> list[tuple[str, int, int]]:
    if not text:
        return []
    chunks: list[tuple[str, int, int]] = []
    start = 0
    while start < len(text) and len(chunks) < MAX_CHUNKS_PER_DOCUMENT:
        end = min(start + CHUNK_CHARS, len(text))
        if end < len(text):
            boundary = max(text.rfind("\n", start + CHUNK_CHARS // 2, end),
                           text.rfind(" ", start + CHUNK_CHARS // 2, end))
            if boundary > start:
                end = boundary
        value = text[start:end].strip()
        if value:
            chunks.append((value, start, end))
        if end >= len(text):
            break
        start = max(start + 1, end - CHUNK_OVERLAP)
    return chunks


def ingest_document(
    connection: sqlite3.Connection,
    filename: str,
    raw: bytes,
    media_type: str | None = None,
    source_uri: str | None = None,
) -> dict[str, Any]:
    metadata = DocumentInput(filename=filename, media_type=media_type, source_uri=source_uri)
    if not raw:
        raise ValueError("Document is empty")
    if len(raw) > MAX_DOCUMENT_BYTES:
        raise ValueError("Document exceeds 30 MiB limit")
    digest = hashlib.sha256(raw).hexdigest()
    existing = connection.execute(
        "SELECT * FROM knowledge_documents WHERE sha256=?", (digest,)
    ).fetchone()
    if existing:
        return {**dict(existing), "duplicate": True}
    text = _normalize_text(metadata.filename, raw)
    chunks = _split_chunks(text)
    now = time.time()
    cursor = connection.execute(
        """INSERT INTO knowledge_documents
           (filename, media_type, source_uri, sha256, byte_size, status, chunk_count, created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, 'indexed', ?, ?, ?)""",
        (metadata.filename, metadata.media_type, metadata.source_uri, digest, len(raw), len(chunks), now, now),
    )
    document_id = int(cursor.lastrowid)
    for index, (content, start, end) in enumerate(chunks):
        cur = connection.execute(
            """INSERT INTO knowledge_chunks(document_id, chunk_index, content, char_start, char_end)
               VALUES (?, ?, ?, ?, ?)""",
            (document_id, index, content, start, end),
        )
        chunk_id = int(cur.lastrowid)
        connection.execute(
            """INSERT INTO knowledge_chunks_fts(content, filename, document_id, chunk_id)
               VALUES (?, ?, ?, ?)""",
            (content, metadata.filename, document_id, chunk_id),
        )
    row = connection.execute("SELECT * FROM knowledge_documents WHERE id=?", (document_id,)).fetchone()
    return {**dict(row), "duplicate": False}


def import_zip_archive(connection: sqlite3.Connection, raw: bytes) -> dict[str, Any]:
    if len(raw) > MAX_ARCHIVE_BYTES:
        raise ValueError("ZIP exceeds 50 MiB limit")
    try:
        archive = zipfile.ZipFile(io.BytesIO(raw))
    except zipfile.BadZipFile as exc:
        raise ValueError("Uploaded file is not a valid ZIP archive") from exc

    infos = [item for item in archive.infolist() if not item.is_dir()]
    if len(infos) > MAX_ARCHIVE_FILES:
        raise ValueError("ZIP contains more than 250 files")
    total = sum(item.file_size for item in infos)
    if total > MAX_ARCHIVE_TOTAL_UNCOMPRESSED:
        raise ValueError("ZIP uncompressed size exceeds 60 MiB")
    imported: list[dict[str, Any]] = []
    skipped: list[dict[str, str]] = []
    for info in infos:
        path = PurePosixPath(info.filename)
        mode = (info.external_attr >> 16) & 0o170000
        if path.is_absolute() or ".." in path.parts or mode == 0o120000:
            skipped.append({"filename": info.filename, "reason": "unsafe archive path or symlink"})
            continue
        if info.file_size > MAX_DOCUMENT_BYTES:
            skipped.append({"filename": info.filename, "reason": "file exceeds 30 MiB"})
            continue
        if path.suffix.lower() not in SUPPORTED_SUFFIXES:
            skipped.append({"filename": info.filename, "reason": "unsupported file type"})
            continue
        try:
            data = archive.read(info)
            result = ingest_document(connection, info.filename, data)
            imported.append(result)
        except (UnicodeDecodeError, ValueError, json.JSONDecodeError) as exc:
            skipped.append({"filename": info.filename, "reason": str(exc)[:240]})
    return {
        "imported_count": len(imported),
        "skipped_count": len(skipped),
        "documents": imported,
        "skipped": skipped,
        "archive_bytes": len(raw),
        "uncompressed_bytes": total,
    }


def list_documents(connection: sqlite3.Connection) -> list[dict[str, Any]]:
    rows = connection.execute(
        """SELECT id, filename, media_type, source_uri, sha256, byte_size,
                  status, chunk_count, created_at, updated_at
           FROM knowledge_documents ORDER BY created_at DESC, id DESC"""
    ).fetchall()
    return [dict(row) for row in rows]


def search_knowledge(connection: sqlite3.Connection, query: str, limit: int = 8) -> list[dict[str, Any]]:
    terms = [term for term in re.findall(r"[\w-]{2,}", query.lower()) if len(term) <= 64]
    if not terms:
        return []
    limit = max(1, min(int(limit), 20))
    match_query = " AND ".join('"' + term.replace('"', '""') + '"' for term in terms[:12])
    try:
        rows = connection.execute(
            """SELECT c.id AS chunk_id, c.document_id, d.filename, d.sha256,
                      c.chunk_index, c.content, bm25(knowledge_chunks_fts) AS rank
               FROM knowledge_chunks_fts f
               JOIN knowledge_chunks c ON c.id = CAST(f.chunk_id AS INTEGER)
               JOIN knowledge_documents d ON d.id = c.document_id
               WHERE knowledge_chunks_fts MATCH ?
               ORDER BY rank LIMIT ?""",
            (match_query, limit),
        ).fetchall()
    except sqlite3.OperationalError:
        return []
    return [dict(row) for row in rows]


def delete_document(connection: sqlite3.Connection, document_id: int) -> bool:
    row = connection.execute(
        "SELECT id FROM knowledge_documents WHERE id=?", (document_id,)
    ).fetchone()
    if not row:
        return False
    chunk_rows = connection.execute(
        "SELECT id FROM knowledge_chunks WHERE document_id=?", (document_id,)
    ).fetchall()
    for chunk in chunk_rows:
        connection.execute("DELETE FROM knowledge_chunks_fts WHERE chunk_id=?", (str(chunk["id"]),))
    connection.execute("DELETE FROM knowledge_chunks WHERE document_id=?", (document_id,))
    connection.execute("DELETE FROM knowledge_documents WHERE id=?", (document_id,))
    return True
