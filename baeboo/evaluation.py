from __future__ import annotations

import sqlite3
from typing import Any

from baeboo.knowledge import search_knowledge


def evaluate_retrieval(
    connection: sqlite3.Connection,
    cases: list[dict[str, Any]],
    k: int = 5,
) -> dict[str, Any]:
    """Evaluate lexical retrieval against caller-supplied expected documents.

    Each case must contain a query and either expected_filenames or
    expected_document_ids. This is an offline metric runner: it does not call
    an LLM, provider API, or external service.
    """
    if not isinstance(cases, list) or not cases:
        raise ValueError("At least one evaluation case is required")
    if len(cases) > 100:
        raise ValueError("At most 100 evaluation cases are allowed")
    if isinstance(k, bool) or not isinstance(k, int) or not 1 <= k <= 20:
        raise ValueError("k must be an integer between 1 and 20")

    results: list[dict[str, Any]] = []
    hit_total = 0
    recall_total = 0.0
    precision_total = 0.0
    reciprocal_rank_total = 0.0

    for index, case in enumerate(cases):
        if not isinstance(case, dict):
            raise ValueError(f"Case {index + 1} must be an object")
        query = case.get("query")
        if not isinstance(query, str) or not query.strip():
            raise ValueError(f"Case {index + 1} requires a non-empty query")

        raw_ids = case.get("expected_document_ids")
        raw_names = case.get("expected_filenames")
        if bool(raw_ids) == bool(raw_names):
            raise ValueError(
                f"Case {index + 1} must provide exactly one of "
                "expected_document_ids or expected_filenames"
            )

        expected_ids: set[int] = set()
        expected_names: set[str] = set()
        if raw_ids:
            if not isinstance(raw_ids, list):
                raise ValueError(f"Case {index + 1} expected_document_ids must be a list")
            try:
                expected_ids = {int(value) for value in raw_ids}
            except (TypeError, ValueError) as exc:
                raise ValueError(f"Case {index + 1} contains an invalid document id") from exc
            if not expected_ids or any(value <= 0 for value in expected_ids):
                raise ValueError(f"Case {index + 1} requires positive expected document ids")
        else:
            if not isinstance(raw_names, list) or not all(
                isinstance(value, str) and value.strip() for value in raw_names
            ):
                raise ValueError(f"Case {index + 1} expected_filenames must be non-empty strings")
            expected_names = {value.strip() for value in raw_names}
            if not expected_names:
                raise ValueError(f"Case {index + 1} requires expected filenames")

        # Collapse multiple matching chunks from the same document. Ranking is
        # document-level, so a long file cannot occupy every top-k position.
        retrieved: list[dict[str, Any]] = []
        seen_ids: set[int] = set()
        for hit in search_knowledge(connection, query.strip(), limit=k):
            document_id = int(hit["document_id"])
            if document_id not in seen_ids:
                seen_ids.add(document_id)
                retrieved.append({
                    "document_id": document_id,
                    "filename": hit["filename"],
                    "chunk_id": hit["chunk_id"],
                    "chunk_index": hit["chunk_index"],
                })

        relevant_ranks = [
            rank
            for rank, item in enumerate(retrieved, start=1)
            if (
                item["document_id"] in expected_ids
                if expected_ids
                else item["filename"] in expected_names
            )
        ]
        expected_count = len(expected_ids or expected_names)
        relevant_count = len(relevant_ranks)
        hit = relevant_count > 0
        reciprocal_rank = 1.0 / relevant_ranks[0] if relevant_ranks else 0.0
        recall = relevant_count / expected_count
        precision = relevant_count / k

        hit_total += int(hit)
        recall_total += recall
        precision_total += precision
        reciprocal_rank_total += reciprocal_rank
        results.append({
            "case": index + 1,
            "query": query.strip(),
            "expected_count": expected_count,
            "retrieved": retrieved,
            "relevant_ranks": relevant_ranks,
            "hit": hit,
            "recall_at_k": round(recall, 4),
            "precision_at_k": round(precision, 4),
            "reciprocal_rank": round(reciprocal_rank, 4),
        })

    count = len(results)
    return {
        "retrieval": "sqlite-fts5-keyword",
        "k": k,
        "total_queries": count,
        "hit_rate_at_k": round(hit_total / count, 4),
        "recall_at_k": round(recall_total / count, 4),
        "precision_at_k": round(precision_total / count, 4),
        "mrr": round(reciprocal_rank_total / count, 4),
        "results": results,
        "note": "Metrics are based on caller-supplied expected documents; no model or paid API is used.",
    }
