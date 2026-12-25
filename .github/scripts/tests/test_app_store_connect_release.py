import importlib.util
import json
import os
import sys
import types
import unittest
from pathlib import Path
from unittest import mock


SCRIPT_PATH = Path(__file__).resolve().parents[1] / "app_store_connect_release.py"


def load_release_module():
    fake_jwt = types.ModuleType("jwt")
    fake_jwt.encode = mock.Mock(side_effect=lambda *args, **kwargs: "signed-token")
    sys.modules["jwt"] = fake_jwt
    spec = importlib.util.spec_from_file_location("app_store_connect_release", SCRIPT_PATH)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


release = load_release_module()


def config():
    return release.Config(
        key_id="KEY123",
        issuer_id="issuer",
        private_key_pem="private-key",
        bundle_id="app.forge.actitout",
        build_number="42",
        wait_seconds=2700,
        group_names=set(),
        default_internal_group_name="Act It Out Internal Testers",
    )


class Response:
    status = 200

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False

    def read(self):
        return json.dumps({"data": []}).encode("utf-8")


class AppStoreConnectTests(unittest.TestCase):
    def setUp(self):
        release.jwt.encode.reset_mock()

    @mock.patch.dict(
        os.environ,
        {
            "APP_STORE_CONNECT_API_KEY_ID": "KEY123",
            "APP_STORE_CONNECT_ISSUER_ID": "issuer",
            "APP_STORE_CONNECT_API_KEY_BASE64": "cHJpdmF0ZS1rZXk=",
            "BUILD_NUMBER": "42",
        },
        clear=True,
    )
    def test_load_config_defaults_to_act_it_out_bundle(self):
        loaded = release.load_config()

        self.assertEqual(loaded.bundle_id, "app.forge.actitout")
        self.assertEqual(loaded.default_internal_group_name, "Act It Out Internal Testers")

    @mock.patch.object(release.urllib.request, "urlopen", return_value=Response())
    def test_request_creates_a_fresh_jwt_every_time(self, urlopen):
        client = release.AppStoreConnect(config())

        client.request("GET", "/apps")
        client.request("GET", "/builds")

        self.assertEqual(release.jwt.encode.call_count, 2)
        first_request = urlopen.call_args_list[0].args[0]
        second_request = urlopen.call_args_list[1].args[0]
        self.assertEqual(first_request.get_header("Authorization"), "Bearer signed-token")
        self.assertEqual(second_request.get_header("Authorization"), "Bearer signed-token")

    def test_jwt_expiration_is_twenty_minutes(self):
        client = release.AppStoreConnect(config())

        with mock.patch.object(release.time, "time", return_value=1_000):
            client._make_token()

        payload = release.jwt.encode.call_args.args[0]
        self.assertEqual(payload["iat"], 1_000)
        self.assertEqual(payload["exp"], 2_200)

    def test_export_compliance_failure_is_fatal(self):
        client = release.AppStoreConnect(config())
        client.request = mock.Mock(side_effect=RuntimeError("Apple rejected PATCH"))

        with self.assertRaisesRegex(RuntimeError, "Apple rejected PATCH"):
            client.set_export_compliance("build-id")

    def test_export_compliance_sets_false(self):
        client = release.AppStoreConnect(config())
        client.request = mock.Mock(return_value=None)

        client.set_export_compliance("build-id")

        client.request.assert_called_once_with(
            "PATCH",
            "/builds/build-id",
            body={
                "data": {
                    "id": "build-id",
                    "type": "builds",
                    "attributes": {"usesNonExemptEncryption": False},
                }
            },
        )


if __name__ == "__main__":
    unittest.main()
