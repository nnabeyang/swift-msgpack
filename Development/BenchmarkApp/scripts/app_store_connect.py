"""The client of the App Store Connect API that the scripts for Xcode Cloud share.

The client signs its token with openssl and uses only the standard library, so that a runner needs nothing installed.
The code comes from SVGUIView's scripts/start-xcode-cloud-build.py (752e4e0).
"""

from __future__ import annotations

import base64
import json
import os
import subprocess
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com"


class APIError(Exception):
    pass


def base64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_signature_to_jws(der: bytes) -> bytes:
    """The ECDSA signature that openssl writes in DER, as JWS wants it: r and s in 32 bytes each."""

    def read_integer(data: bytes, offset: int) -> tuple[bytes, int]:
        if data[offset] != 0x02:
            raise ValueError("not a DER integer")
        length = data[offset + 1]
        start = offset + 2
        return data[start : start + length], start + length

    if der[0] != 0x30:
        raise ValueError("not a DER sequence")
    # The sequence of two 32-byte integers is shorter than 128 bytes, so its length takes one byte.
    r, offset = read_integer(der, 2)
    s, _ = read_integer(der, offset)
    return r.lstrip(b"\0").rjust(32, b"\0") + s.lstrip(b"\0").rjust(32, b"\0")


def make_token(issuer_id: str, key_id: str, private_key: str) -> str:
    """A token for the App Store Connect API, valid for 15 minutes."""
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    now = int(time.time())
    payload = {"iss": issuer_id, "iat": now, "exp": now + 15 * 60, "aud": "appstoreconnect-v1"}
    signing_input = f"{base64url(json.dumps(header).encode())}.{base64url(json.dumps(payload).encode())}"
    with tempfile.NamedTemporaryFile("w", suffix=".p8") as key_file:
        key_file.write(private_key)
        key_file.flush()
        der = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", key_file.name],
            input=signing_input.encode(),
            capture_output=True,
            check=True,
        ).stdout
    return f"{signing_input}.{base64url(der_signature_to_jws(der))}"


class Client:
    def __init__(self, token: str):
        self.token = token

    def request(self, method: str, path_or_url: str, body: dict | None = None) -> dict:
        url = path_or_url if path_or_url.startswith("https://") else API + path_or_url
        request = urllib.request.Request(
            url,
            method=method,
            data=json.dumps(body).encode() if body is not None else None,
            headers={"Authorization": f"Bearer {self.token}", "Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(request) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            try:
                errors = json.load(error).get("errors", [])
                details = "; ".join(f"{e.get('title')}: {e.get('detail')}" for e in errors)
            except (ValueError, AttributeError):
                details = ""
            raise APIError(f"{method} {urllib.parse.urlsplit(url).path} failed with {error.code}. {details}") from None

    def all(self, path: str) -> list[dict]:
        """Every resource of a collection, following the pages."""
        resources = []
        url = path + ("&" if "?" in path else "?") + "limit=200"
        while url:
            page = self.request("GET", url)
            resources.extend(page["data"])
            url = page.get("links", {}).get("next")
        return resources


def find(resources: list[dict], description: str, predicate, name=lambda r: r["attributes"]["name"]) -> dict:
    matches = [resource for resource in resources if predicate(resource)]
    if len(matches) != 1:
        found = ", ".join(str(name(resource)) for resource in resources) or "none"
        raise APIError(f"Found {len(matches)} {description}, not one. There are: {found}.")
    return matches[0]


def client_from_environment() -> Client:
    """A client with the API key of the environment: ASC_ISSUER_ID, ASC_KEY_ID and ASC_PRIVATE_KEY, the contents of
    the .p8 file. Raises KeyError with the name of a variable that isn't set."""
    issuer_id, key_id, private_key = (os.environ[name] for name in ("ASC_ISSUER_ID", "ASC_KEY_ID", "ASC_PRIVATE_KEY"))
    return Client(make_token(issuer_id, key_id, private_key))
