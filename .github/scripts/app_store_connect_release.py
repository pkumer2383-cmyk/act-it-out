#!/usr/bin/env python3
"""Finalize a Act It Out TestFlight upload through the App Store Connect API.

The upload tool can report success before App Store Connect finishes processing
the build or before the build is attached to any tester group. This script makes
that state visible in CI and performs the safe release finalization steps:

1. Locate the app by bundle id.
2. Locate the just-uploaded build by build number.
3. Wait for Apple build processing to finish.
4. Confirm the build uses no non-exempt encryption.
5. Attach the valid build to internal beta groups, or named groups if supplied.
"""

from __future__ import annotations

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from typing import Any

import jwt


API_ROOT = "https://api.appstoreconnect.apple.com/v1"


@dataclass(frozen=True)
class Config:
    key_id: str
    issuer_id: str
    private_key_pem: str
    bundle_id: str
    build_number: str
    wait_seconds: int
    group_names: set[str]
    default_internal_group_name: str


def env_required(name: str) -> str:
    value = os.environ.get(name, "").strip()
    if not value:
        raise SystemExit(f"Missing required environment variable: {name}")
    return value


def decode_key(value: str) -> str:
    cleaned = "".join(
        line.strip()
        for line in value.splitlines()
        if line.strip() and not line.strip().startswith("-----")
    )
    try:
        return base64.b64decode(cleaned).decode("utf-8")
    except Exception:
        # Some local runs may provide the raw p8 body. Keep that path tolerant.
        if "PRIVATE KEY" in value:
            return value
        raise


def load_config() -> Config:
    wait_minutes = int(os.environ.get("WAIT_FOR_PROCESSING_MINUTES", "45"))
    group_names = {
        item.strip()
        for item in os.environ.get("TESTFLIGHT_GROUP_NAMES", "").split(",")
        if item.strip()
    }
    return Config(
        key_id=env_required("APP_STORE_CONNECT_API_KEY_ID"),
        issuer_id=env_required("APP_STORE_CONNECT_ISSUER_ID"),
        private_key_pem=decode_key(env_required("APP_STORE_CONNECT_API_KEY_BASE64")),
        bundle_id=os.environ.get("APP_BUNDLE_ID", "app.forge.actitout").strip(),
        build_number=env_required("BUILD_NUMBER"),
        wait_seconds=wait_minutes * 60,
        group_names=group_names,
        default_internal_group_name=os.environ.get(
            "DEFAULT_INTERNAL_TESTFLIGHT_GROUP_NAME",
            "Act It Out Internal Testers",
        ).strip(),
    )


class AppStoreConnect:
    def __init__(self, config: Config) -> None:
        self.config = config

    def _make_token(self) -> str:
        now = int(time.time())
        payload = {
            "iss": self.config.issuer_id,
            "iat": now,
            "exp": now + 20 * 60,
            "aud": "appstoreconnect-v1",
        }
        headers = {"kid": self.config.key_id, "typ": "JWT"}
        return jwt.encode(
            payload,
            self.config.private_key_pem,
            algorithm="ES256",
            headers=headers,
        )

    def request(
        self,
        method: str,
        path: str,
        body: dict[str, Any] | None = None,
        ok: tuple[int, ...] = (200, 201, 204),
    ) -> dict[str, Any] | None:
        data = None
        headers = {
            # App Store Connect JWTs may live for at most 20 minutes. Generate a
            # token per request so polling remains authenticated across the
            # workflow's 45-minute processing window.
            "Authorization": f"Bearer {self._make_token()}",
            "Accept": "application/json",
        }
        if body is not None:
            data = json.dumps(body).encode("utf-8")
            headers["Content-Type"] = "application/json"

        req = urllib.request.Request(
            f"{API_ROOT}{path}",
            data=data,
            headers=headers,
            method=method,
        )

        try:
            with urllib.request.urlopen(req, timeout=60) as response:
                raw = response.read().decode("utf-8")
                if response.status not in ok:
                    raise RuntimeError(f"{method} {path} returned {response.status}: {raw}")
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as exc:
            raw = exc.read().decode("utf-8", errors="replace")
            raise RuntimeError(f"{method} {path} returned {exc.code}: {raw}") from exc

    @staticmethod
    def query(params: dict[str, str]) -> str:
        return urllib.parse.urlencode(params, safe=",")

    def get_app(self) -> dict[str, Any]:
        params = self.query(
            {
                "filter[bundleId]": self.config.bundle_id,
                "fields[apps]": "bundleId,name,sku",
                "limit": "1",
            }
        )
        response = self.request("GET", f"/apps?{params}")
        apps = (response or {}).get("data", [])
        if not apps:
            raise SystemExit(f"No App Store Connect app found for {self.config.bundle_id}")
        app = apps[0]
        attrs = app.get("attributes", {})
        print(f"Found app: {attrs.get('name', '(unnamed)')} ({attrs.get('bundleId')})")
        return app

    def get_build(self, app_id: str) -> dict[str, Any] | None:
        fields = ",".join(
            [
                "version",
                "processingState",
                "uploadedDate",
                "usesNonExemptEncryption",
                "expired",
                "expirationDate",
            ]
        )
        params = self.query(
            {
                "filter[app]": app_id,
                # In App Store Connect's Builds API, attributes.version is the
                # uploaded build number (CFBundleVersion), not the marketing
                # version (CFBundleShortVersionString).
                "filter[version]": self.config.build_number,
                "fields[builds]": fields,
                "sort": "-uploadedDate",
                "limit": "1",
            }
        )
        response = self.request("GET", f"/builds?{params}")
        builds = (response or {}).get("data", [])
        return builds[0] if builds else None

    def wait_for_build(self, app_id: str) -> dict[str, Any]:
        deadline = time.monotonic() + self.config.wait_seconds
        last_state = None

        while True:
            build = self.get_build(app_id)
            if build:
                attrs = build.get("attributes", {})
                state = attrs.get("processingState", "UNKNOWN")
                if state != last_state:
                    print(
                        "Build state:",
                        f"build={attrs.get('version')}",
                        f"processingState={state}",
                        f"uploadedDate={attrs.get('uploadedDate')}",
                    )
                    last_state = state
                if state == "VALID":
                    return build
                if state in {"FAILED", "INVALID"}:
                    raise SystemExit(f"App Store Connect build processing ended as {state}.")
            else:
                print(
                    "Build is not listed in App Store Connect yet:",
                    f"build={self.config.build_number}",
                )

            if time.monotonic() >= deadline:
                raise SystemExit(
                    "Timed out waiting for App Store Connect processing. "
                    f"Last state was {last_state or 'not listed'}."
                )
            time.sleep(30)

    def set_export_compliance(self, build_id: str) -> None:
        body = {
            "data": {
                "id": build_id,
                "type": "builds",
                "attributes": {"usesNonExemptEncryption": False},
            }
        }
        self.request("PATCH", f"/builds/{build_id}", body=body)
        print("Confirmed export compliance: usesNonExemptEncryption=false")

    def beta_groups(self, app_id: str) -> list[dict[str, Any]]:
        params = self.query(
            {
                "fields[betaGroups]": "name,isInternalGroup,publicLinkEnabled",
                "limit": "200",
            }
        )
        response = self.request("GET", f"/apps/{app_id}/betaGroups?{params}")
        return (response or {}).get("data", [])

    def create_internal_beta_group(self, app_id: str) -> dict[str, Any]:
        name = self.config.default_internal_group_name
        body = {
            "data": {
                "type": "betaGroups",
                "attributes": {
                    "name": name,
                    "isInternalGroup": True,
                },
                "relationships": {
                    "app": {"data": {"id": app_id, "type": "apps"}},
                },
            }
        }
        response = self.request("POST", "/betaGroups", body=body)
        group = (response or {}).get("data")
        if not group:
            raise RuntimeError(f"Could not create internal beta group: {name}")
        print(f"Created internal beta group: {name}")
        return group

    def attach_to_beta_groups(self, app_id: str, build_id: str) -> None:
        groups = self.beta_groups(app_id)
        if self.config.group_names:
            selected = [
                group
                for group in groups
                if group.get("attributes", {}).get("name") in self.config.group_names
            ]
        else:
            selected = [
                group
                for group in groups
                if group.get("attributes", {}).get("isInternalGroup") is True
            ]

        if not selected and not self.config.group_names:
            selected = [self.create_internal_beta_group(app_id)]

        if not selected:
            available = ", ".join(
                sorted(group.get("attributes", {}).get("name", "(unnamed)") for group in groups)
            )
            requested = ", ".join(sorted(self.config.group_names)) or "internal groups"
            raise RuntimeError(
                "No beta groups matched the requested selection "
                f"({requested}). Available groups: {available or '(none)'}"
            )

        for group in selected:
            group_id = group["id"]
            attrs = group.get("attributes", {})
            name = attrs.get("name", group_id)
            body = {"data": [{"id": build_id, "type": "builds"}]}
            try:
                self.request(
                    "POST",
                    f"/betaGroups/{group_id}/relationships/builds",
                    body=body,
                    ok=(200, 201, 204, 409),
                )
                print(f"Attached build to beta group: {name}")
            except RuntimeError as exc:
                if "409" in str(exc):
                    print(f"Build already attached to beta group: {name}")
                else:
                    raise


def main() -> int:
    config = load_config()
    client = AppStoreConnect(config)
    app = client.get_app()
    build = client.wait_for_build(app["id"])
    build_id = build["id"]
    client.set_export_compliance(build_id)
    client.attach_to_beta_groups(app["id"], build_id)
    print(
        "TestFlight finalization complete:",
        f"build={config.build_number}",
        f"buildId={build_id}",
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
