from __future__ import annotations

import base64
import binascii
import ipaddress
import secrets
from collections.abc import Mapping


def is_loopback_host(host: str | None) -> bool:
    """Return True only for localhost or an IP address in the loopback range."""
    if not host:
        return False
    candidate = host.strip().strip("[]")
    if candidate.lower().rstrip(".") == "localhost":
        return True
    # Strip an IPv6 zone identifier before parsing.
    candidate = candidate.split("%", 1)[0]
    try:
        return ipaddress.ip_address(candidate).is_loopback
    except ValueError:
        return False


def basic_auth_matches(header: str, expected_user: str, expected_password: str) -> bool:
    """Constant-time comparison for HTTP Basic credentials; malformed input fails closed."""
    try:
        scheme, token = header.split(" ", 1)
        if scheme.lower() != "basic":
            return False
        decoded = base64.b64decode(token, validate=True).decode("utf-8")
        supplied_user, supplied_password = decoded.split(":", 1)
    except (ValueError, UnicodeDecodeError, binascii.Error):
        return False
    user_ok = secrets.compare_digest(supplied_user, expected_user)
    password_ok = secrets.compare_digest(supplied_password, expected_password)
    return user_ok and password_ok


def production_config_errors(env: Mapping[str, str]) -> list[str]:
    """Return startup blockers for production; development is deliberately unaffected."""
    if env.get("BAEBOO_ENV", "development").strip().lower() != "production":
        return []

    errors: list[str] = []
    master_key = env.get("BAEBOO_MASTER_KEY", "").strip()
    admin_user = env.get("BAEBOO_ADMIN_USER", "").strip()
    admin_password = env.get("BAEBOO_ADMIN_PASSWORD", "").strip()
    placeholder_markers = ("replace", "change-me", "changeme", "your-", "example")

    if len(master_key) < 32 or any(marker in master_key.lower() for marker in placeholder_markers):
        errors.append("BAEBOO_MASTER_KEY must be at least 32 characters and must not be a placeholder")
    if not admin_user or any(marker in admin_user.lower() for marker in placeholder_markers):
        errors.append("BAEBOO_ADMIN_USER must be set to a non-placeholder value")
    if len(admin_password) < 16 or any(marker in admin_password.lower() for marker in placeholder_markers):
        errors.append("BAEBOO_ADMIN_PASSWORD must be at least 16 characters and must not be a placeholder")
    if admin_user and admin_password and secrets.compare_digest(admin_user, admin_password):
        errors.append("BAEBOO_ADMIN_USER and BAEBOO_ADMIN_PASSWORD must be different")
    return errors
