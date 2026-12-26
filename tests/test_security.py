from __future__ import annotations

import base64
import unittest

from baeboo.security import basic_auth_matches, is_loopback_host, production_config_errors


class LoopbackTests(unittest.TestCase):
    def test_ipv4_loopback(self):
        self.assertTrue(is_loopback_host("127.0.0.1"))

    def test_ipv6_loopback(self):
        self.assertTrue(is_loopback_host("::1"))

    def test_localhost(self):
        self.assertTrue(is_loopback_host("localhost"))

    def test_public_or_unknown_hosts_are_not_loopback(self):
        self.assertFalse(is_loopback_host("0.0.0.0"))
        self.assertFalse(is_loopback_host("192.0.2.10"))
        self.assertFalse(is_loopback_host("proxy.internal"))
        self.assertFalse(is_loopback_host(None))


class BasicAuthTests(unittest.TestCase):
    def test_valid_credentials(self):
        token = base64.b64encode(b"admin:correct-horse-battery").decode("ascii")
        self.assertTrue(basic_auth_matches("Basic " + token, "admin", "correct-horse-battery"))

    def test_wrong_password_fails(self):
        token = base64.b64encode(b"admin:wrong-password").decode("ascii")
        self.assertFalse(basic_auth_matches("Basic " + token, "admin", "correct-horse-battery"))

    def test_malformed_or_wrong_scheme_fails(self):
        self.assertFalse(basic_auth_matches("Bearer abc", "admin", "correct-horse-battery"))
        self.assertFalse(basic_auth_matches("Basic !!!", "admin", "correct-horse-battery"))
        self.assertFalse(basic_auth_matches("", "admin", "correct-horse-battery"))


class ProductionConfigTests(unittest.TestCase):
    def test_development_does_not_require_production_secrets(self):
        self.assertEqual(production_config_errors({"BAEBOO_ENV": "development"}), [])

    def test_production_requires_real_secrets_and_credentials(self):
        errors = production_config_errors({"BAEBOO_ENV": "production"})
        self.assertEqual(len(errors), 3)

    def test_valid_production_configuration_passes(self):
        env = {
            "BAEBOO_ENV": "production",
            "BAEBOO_MASTER_KEY": "a" * 64,
            "BAEBOO_ADMIN_USER": "baeboo-admin",
            "BAEBOO_ADMIN_PASSWORD": "a-very-long-unique-password",
        }
        self.assertEqual(production_config_errors(env), [])

    def test_placeholder_secrets_are_rejected(self):
        env = {
            "BAEBOO_ENV": "production",
            "BAEBOO_MASTER_KEY": "replace-with-a-long-random-secret-value",
            "BAEBOO_ADMIN_USER": "admin",
            "BAEBOO_ADMIN_PASSWORD": "replace-with-a-long-unique-password",
        }
        self.assertTrue(production_config_errors(env))


if __name__ == "__main__":
    unittest.main()
