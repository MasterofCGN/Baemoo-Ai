from __future__ import annotations

import sqlite3
import unittest

from baeboo.evaluation import evaluate_retrieval
from baeboo.knowledge import init_knowledge_store, ingest_document


class RetrievalEvaluationTests(unittest.TestCase):
    def setUp(self):
        self.connection = sqlite3.connect(":memory:")
        self.connection.row_factory = sqlite3.Row
        init_knowledge_store(self.connection)
        ingest_document(
            self.connection,
            "retrieval-guide.md",
            b"# Retrieval\nHybrid retrieval combines keyword matching with vector search.",
        )
        ingest_document(
            self.connection,
            "billing-guide.md",
            b"# Billing\nInvoices contain line items and payment status.",
        )

    def tearDown(self):
        self.connection.close()

    def test_reports_hit_recall_precision_and_mrr(self):
        result = evaluate_retrieval(
            self.connection,
            [{"query": "hybrid retrieval", "expected_filenames": ["retrieval-guide.md"]}],
            k=5,
        )
        self.assertEqual(result["total_queries"], 1)
        self.assertEqual(result["hit_rate_at_k"], 1.0)
        self.assertEqual(result["recall_at_k"], 1.0)
        self.assertEqual(result["mrr"], 1.0)
        self.assertEqual(result["results"][0]["retrieved"][0]["filename"], "retrieval-guide.md")

    def test_reports_zero_for_missed_relevant_document(self):
        result = evaluate_retrieval(
            self.connection,
            [{"query": "hybrid retrieval", "expected_filenames": ["billing-guide.md"]}],
            k=5,
        )
        self.assertEqual(result["hit_rate_at_k"], 0.0)
        self.assertEqual(result["recall_at_k"], 0.0)
        self.assertEqual(result["mrr"], 0.0)

    def test_accepts_expected_document_ids(self):
        doc = ingest_document(self.connection, "extra.md", b"Agent runtime orchestration.")
        result = evaluate_retrieval(
            self.connection,
            [{"query": "agent runtime", "expected_document_ids": [doc["id"]]}],
        )
        self.assertEqual(result["hit_rate_at_k"], 1.0)

    def test_rejects_invalid_cases_and_k(self):
        invalid_inputs = [
            ([], 5),
            ([{"query": "", "expected_filenames": ["x.md"]}], 5),
            ([{"query": "x", "expected_filenames": ["x.md"], "expected_document_ids": [1]}], 5),
            ([{"query": "x"}], 5),
            ([{"query": "x", "expected_filenames": ["x.md"]}], 0),
            ([{"query": "x", "expected_filenames": ["x.md"]}], 21),
        ]
        for cases, k in invalid_inputs:
            with self.subTest(cases=cases, k=k):
                with self.assertRaises(ValueError):
                    evaluate_retrieval(self.connection, cases, k=k)


if __name__ == "__main__":
    unittest.main()
