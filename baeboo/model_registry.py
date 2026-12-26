from __future__ import annotations

import json
import re
import sqlite3
import time
from typing import Any

from pydantic import BaseModel, ConfigDict, Field, field_validator


_MODEL_ID = re.compile(r"^[a-zA-Z0-9][a-zA-Z0-9._:/-]{1,159}$")
_STATES = {"draft", "registered", "evaluating", "ready", "deprecated", "archived"}


class ModelRecord(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    model_id: str = Field(min_length=2, max_length=160)
    display_name: str = Field(min_length=1, max_length=200)
    provider: str = Field(min_length=1, max_length=100)
    version: str = Field(min_length=1, max_length=100)
    architecture: str | None = Field(default=None, max_length=160)
    tokenizer: str | None = Field(default=None, max_length=200)
    context_window: int | None = Field(default=None, ge=1, le=10_000_000)
    modalities: list[str] = Field(default_factory=list, max_length=20)
    weights_uri: str | None = Field(default=None, max_length=2000)
    dataset_lineage: list[dict[str, Any]] = Field(default_factory=list, max_length=500)
    training_runs: list[dict[str, Any]] = Field(default_factory=list, max_length=500)
    eval_metrics: dict[str, Any] = Field(default_factory=dict)
    serving_endpoint: str | None = Field(default=None, max_length=2000)
    status: str = "draft"

    @field_validator("model_id")
    @classmethod
    def validate_model_id(cls, value: str) -> str:
        if not _MODEL_ID.fullmatch(value):
            raise ValueError("model_id must be a stable identifier using letters, digits, . _ : / -")
        return value

    @field_validator("status")
    @classmethod
    def validate_status(cls, value: str) -> str:
        if value not in _STATES:
            raise ValueError(f"status must be one of: {', '.join(sorted(_STATES))}")
        return value


def init_model_registry(connection: sqlite3.Connection) -> None:
    connection.execute(
        """
        CREATE TABLE IF NOT EXISTS model_registry (
            model_id TEXT PRIMARY KEY,
            display_name TEXT NOT NULL,
            provider TEXT NOT NULL,
            version TEXT NOT NULL,
            architecture TEXT,
            tokenizer TEXT,
            context_window INTEGER,
            modalities_json TEXT NOT NULL,
            weights_uri TEXT,
            dataset_lineage_json TEXT NOT NULL,
            training_runs_json TEXT NOT NULL,
            eval_metrics_json TEXT NOT NULL,
            serving_endpoint TEXT,
            status TEXT NOT NULL,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL
        )
        """
    )


def _serialize(record: ModelRecord) -> dict[str, Any]:
    data = record.model_dump()
    data["modalities_json"] = json.dumps(data.pop("modalities"), ensure_ascii=False)
    data["dataset_lineage_json"] = json.dumps(data.pop("dataset_lineage"), ensure_ascii=False)
    data["training_runs_json"] = json.dumps(data.pop("training_runs"), ensure_ascii=False)
    data["eval_metrics_json"] = json.dumps(data.pop("eval_metrics"), ensure_ascii=False)
    return data


def _deserialize(row: sqlite3.Row) -> dict[str, Any]:
    item = dict(row)
    item["modalities"] = json.loads(item.pop("modalities_json"))
    item["dataset_lineage"] = json.loads(item.pop("dataset_lineage_json"))
    item["training_runs"] = json.loads(item.pop("training_runs_json"))
    item["eval_metrics"] = json.loads(item.pop("eval_metrics_json"))
    return item


def list_models(connection: sqlite3.Connection) -> list[dict[str, Any]]:
    rows = connection.execute(
        "SELECT * FROM model_registry ORDER BY updated_at DESC, model_id"
    ).fetchall()
    return [_deserialize(row) for row in rows]


def get_model(connection: sqlite3.Connection, model_id: str) -> dict[str, Any] | None:
    row = connection.execute(
        "SELECT * FROM model_registry WHERE model_id=?", (model_id,)
    ).fetchone()
    return _deserialize(row) if row else None


def create_model(connection: sqlite3.Connection, record: ModelRecord) -> dict[str, Any]:
    data = _serialize(record)
    now = time.time()
    columns = list(data)
    values = [data[column] for column in columns]
    columns.extend(["created_at", "updated_at"])
    values.extend([now, now])
    placeholders = ",".join("?" for _ in columns)
    connection.execute(
        f"INSERT INTO model_registry ({','.join(columns)}) VALUES ({placeholders})",
        values,
    )
    return get_model(connection, record.model_id)  # type: ignore[return-value]


def update_model(
    connection: sqlite3.Connection, model_id: str, record: ModelRecord
) -> dict[str, Any] | None:
    if model_id != record.model_id:
        raise ValueError("model_id is immutable; create a new model ID instead")
    data = _serialize(record)
    assignments = ",".join(f"{column}=?" for column in data)
    connection.execute(
        f"UPDATE model_registry SET {assignments}, updated_at=? WHERE model_id=?",
        [*data.values(), time.time(), model_id],
    )
    return get_model(connection, model_id)


def delete_model(connection: sqlite3.Connection, model_id: str) -> bool:
    cursor = connection.execute("DELETE FROM model_registry WHERE model_id=?", (model_id,))
    return cursor.rowcount > 0
