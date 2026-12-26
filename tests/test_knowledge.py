from __future__ import annotations

import io
import sqlite3
import unittest
import zipfile

from baeboo.knowledge import (
    delete_document,
    import_zip_archive,
    init_knowledge_store,
    ingest_document,
    list_documents,
    search_knowledge,
)


class KnowledgeStoreTests(unittest.TestCase):
    def setUp(self):
        self.connection = sqlite3.connect(":memory:")
        self.connection.row_factory = sqlite3.Row
        init_knowledge_store(self.connection)

    def tearDown(self):
        self.connection.close()

    def test_ingest_and_search_markdown(self):
        result = ingest_document(
            self.connection,
            "architecture.md",
            b"# Retrieval\nHybrid retrieval combines keyword search with vector search.",
            "text/markdown",
        )
        self.assertEqual(result["chunk_count"], 1)
        hits = search_knowledge(self.connection, "hybrid retrieval")
        self.assertEqual(len(hits), 1)
        self.assertEqual(hits[0]["filename"], "architecture.md")

    def test_duplicate_content_is_idempotent(self):
        first = ingest_document(self.connection, "a.txt", b"same knowledge")
        second = ingest_document(self.connection, "renamed.txt", b"same knowledge")
        self.assertFalse(first["duplicate"])
        self.assertTrue(second["duplicate"])
        self.assertEqual(len(list_documents(self.connection)), 1)

    def test_html_scripts_are_not_indexed(self):
        ingest_document(
            self.connection,
            "page.html",
            b"<h1>Safe title</h1><script>secretInjectedText()</script><p>Visible content</p>",
        )
        self.assertEqual(len(search_knowledge(self.connection, "visible content")), 1)
        self.assertEqual(search_knowledge(self.connection, "secretInjectedText"), [])

    def test_rejects_unsupported_and_oversized_files(self):
        with self.assertRaises(ValueError):
            ingest_document(self.connection, "payload.exe", b"no")
        with self.assertRaises(ValueError):
            ingest_document(self.connection, "huge.txt", b"x" * (30 * 1024 * 1024 + 1))

    def test_zip_import_skips_unsupported_files_and_rejects_traversal(self):
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, "w") as archive:
            archive.writestr("docs/guide.md", "# Safe\nUse retrieval")
            archive.writestr("../escape.txt", "do not extract")
            archive.writestr("binary.exe", "skip")
        result = import_zip_archive(self.connection, stream.getvalue())
        self.assertEqual(result["imported_count"], 1)
        self.assertEqual(result["skipped_count"], 2)
        self.assertEqual(len(search_knowledge(self.connection, "retrieval")), 1)

    def test_delete_removes_document_and_search_index(self):
        doc = ingest_document(self.connection, "delete.md", b"temporary indexed note")
        self.assertTrue(delete_document(self.connection, doc["id"]))
        self.assertFalse(delete_document(self.connection, doc["id"]))
        self.assertEqual(search_knowledge(self.connection, "temporary indexed"), [])
        self.assertEqual(list_documents(self.connection), [])


if __name__ == "__main__":
    unittest.main()
