from __future__ import annotations

import sqlite3
import unittest

from pydantic import ValidationError

from baeboo.model_registry import (
    ModelRecord,
    create_model,
    delete_model,
    get_model,
    init_model_registry,
    list_models,
    update_model,
)


class ModelRegistryTests(unittest.TestCase):
    def setUp(self):
        self.connection = sqlite3.connect(":memory:")
        self.connection.row_factory = sqlite3.Row
        init_model_registry(self.connection)

    def tearDown(self):
        self.connection.close()

    def sample(self, **overrides):
        values = {
            "model_id": "baemoo/base-001",
            "display_name": "BaeMoo Base",
            "provider": "self-hosted",
            "version": "0.1.0",
            "architecture": "transformer",
            "tokenizer": "baemoo-tokenizer-v1",
            "context_window": 8192,
            "modalities": ["text"],
            "weights_uri": "artifact://models/baemoo/base-001",
            "dataset_lineage": [{"dataset_id": "corpus-th-001", "version": "1"}],
            "training_runs": [{"run_id": "train-001", "status": "completed"}],
            "eval_metrics": {"accuracy": 0.82},
            "serving_endpoint": None,
            "status": "registered",
        }
        values.update(overrides)
        return ModelRecord(**values)

    def test_create_read_and_list_model(self):
        created = create_model(self.connection, self.sample())
        self.assertEqual(created["model_id"], "baemoo/base-001")
        self.assertEqual(created["dataset_lineage"][0]["dataset_id"], "corpus-th-001")
        self.assertEqual(len(list_models(self.connection)), 1)
        self.assertEqual(get_model(self.connection, "baemoo/base-001")["eval_metrics"]["accuracy"], 0.82)

    def test_update_model_preserves_identity(self):
        create_model(self.connection, self.sample())
        updated = update_model(
            self.connection,
            "baemoo/base-001",
            self.sample(display_name="BaeMoo Base v2", version="0.2.0"),
        )
        self.assertEqual(updated["display_name"], "BaeMoo Base v2")
        self.assertEqual(updated["version"], "0.2.0")

    def test_model_id_cannot_be_changed_by_update(self):
        create_model(self.connection, self.sample())
        with self.assertRaises(ValueError):
            update_model(
                self.connection,
                "baemoo/base-001",
                self.sample(model_id="baemoo/renamed"),
            )

    def test_invalid_status_and_identifier_are_rejected(self):
        with self.assertRaises(ValidationError):
            self.sample(status="launched")
        with self.assertRaises(ValidationError):
            self.sample(model_id="../secrets")

    def test_delete_model(self):
        create_model(self.connection, self.sample())
        self.assertTrue(delete_model(self.connection, "baemoo/base-001"))
        self.assertFalse(delete_model(self.connection, "baemoo/base-001"))
        self.assertIsNone(get_model(self.connection, "baemoo/base-001"))


if __name__ == "__main__":
    unittest.main()
