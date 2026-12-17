"""Synthetic release workflow tests; no GitHub calls, secrets or publication."""
import os
from pathlib import Path
import subprocess
import tempfile
import textwrap
import unittest
import zipfile


ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = ROOT / ".github/workflows/prerelease-android.yml"
SIGNER = "5107e2606ead1f73cbfff8075291ac1f589dc831daf139f5e4dc061e1a785211"
TAG = "v0.4.11-arm64-build-32"
APK = f"Grove-{TAG}.apk"
SHA = "a" * 40

FAKE_GH = r"""
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys

args = sys.argv[1:]
scenario = os.environ['SCENARIO']
tag, apk, sha = (os.environ[k] for k in ['TEST_TAG', 'TEST_APK', 'SOURCE_SHA'])
log = Path(os.environ['CALL_LOG'])
with log.open('a') as stream:
    print(' '.join(args), file=stream)

def response(value):
    print(json.dumps(value))

release = {
    'id': 789, 'draft': True, 'prerelease': True, 'tag_name': tag,
    'target_commitish': sha,
}
if args[0] == 'run':
    assert args[1:3] == ['download', '123']
    assert args[args.index('--name') + 1] == apk
    shutil.copyfile(os.environ['TEST_FIXTURE'], Path(args[-1]) / apk)
elif args[0] == 'release':
    assert args[1:5] == ['upload', tag, apk, 'SHA256SUMS.txt']
elif args[-1] == 'repos/s4daharu/grove/actions/runs/123':
    response({
        'path': '.github/workflows/build-android.yml', 'event': 'push',
        'head_branch': 'main', 'head_repository': {
            'full_name': 'fork/grove' if scenario == 'fork' else 's4daharu/grove',
        },
        'head_sha': sha, 'run_number': 32, 'run_attempt': 1,
        'status': 'completed', 'conclusion': 'success',
    })
elif args[-1].endswith('/artifacts'):
    candidate = {'name': apk, 'expired': False}
    response({'artifacts': [candidate, candidate] if scenario == 'duplicate' else [candidate]})
elif '/git/matching-refs/' in args[-1]:
    response([{'ref': f'refs/tags/{tag}'}] if scenario == 'existing_tag' else [])
elif args == ['api', '--paginate', 'repos/s4daharu/grove/releases']:
    response([])
elif args[:3] == ['api', '--method', 'POST']:
    assert 'draft=true' in args and 'prerelease=true' in args
    assert 'make_latest=false' in args and 'target_commitish=' + sha in args
    response(release)
elif args[:3] == ['api', '--method', 'PATCH']:
    assert 'draft=false' in args and 'prerelease=true' in args and 'make_latest=false' in args
    print(f'https://example.invalid/releases/{tag}')
elif '/git/ref/tags/' in args[-1]:
    response({'object': {'type': 'commit', 'sha': sha}})
elif args[-1].endswith('/releases/789'):
    assets = [
        {'name': name, 'digest': 'sha256:' + hashlib.sha256(Path(name).read_bytes()).hexdigest()}
        for name in [apk, 'SHA256SUMS.txt']
    ]
    if scenario == 'digest':
        assets[0]['digest'] = 'sha256:' + 'f' * 64
    response(dict(release, assets=assets))
else:
    raise AssertionError(args)
"""


class PrereleaseWorkflowTests(unittest.TestCase):
    def run_scenario(self, scenario, *, signer_output=None, signer_status=0):
        script = textwrap.dedent(WORKFLOW.read_text().split("        run: |\n", 1)[1])
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            bin_dir = work / "bin"
            bin_dir.mkdir()
            sdk = work / "sdk"
            tools = sdk / "build-tools/37.0.0"
            tools.mkdir(parents=True)

            def executable(path, contents):
                path.write_text(contents)
                path.chmod(0o700)

            executable(bin_dir / "gh", "#!/usr/bin/env python3\n" + FAKE_GH)
            digest = "b" * 64 if scenario == "signer" else SIGNER
            if signer_output is None:
                signer_output = f"V2 Signer: certificate SHA-256 digest: {digest}"
            executable(
                tools / "apksigner",
                f"#!/bin/sh\ncat <<'CERTS'\n{signer_output}\nCERTS\nexit {signer_status}\n",
            )
            app_id = "com.grove.app.beta" if scenario == "beta" else "com.grove.app"
            executable(
                tools / "aapt",
                "#!/bin/sh\ncat <<'BADGING'\n"
                f"package: name='{app_id}' versionCode='411' versionName='0.4.11'\n"
                "BADGING\n",
            )
            fixture = work / "fixture.apk"
            with zipfile.ZipFile(fixture, "w") as archive:
                archive.writestr("lib/arm64-v8a/libapp.so", "synthetic")
                if scenario == "abi":
                    archive.writestr("lib/x86_64/libapp.so", "synthetic")
            call_log = work / "calls.log"
            result = subprocess.run(
                ["bash", "-c", script],
                cwd=work,
                env={
                    **os.environ,
                    "PATH": f"{bin_dir}:{os.environ['PATH']}",
                    "GITHUB_REPOSITORY": "s4daharu/grove",
                    "GITHUB_STEP_SUMMARY": str(work / "summary"),
                    "SOURCE_RUN": "123",
                    "SOURCE_NUMBER": "32",
                    "SOURCE_ATTEMPT": "1",
                    "SOURCE_SHA": SHA,
                    "GROVE_SIGNER": SIGNER,
                    "ANDROID_HOME": str(sdk),
                    "TEST_TAG": TAG,
                    "TEST_APK": APK,
                    "TEST_FIXTURE": str(fixture),
                    "CALL_LOG": str(call_log),
                    "SCENARIO": scenario,
                },
                capture_output=True, text=True, check=False, timeout=15,
            )
            return result, call_log.read_text()

    def test_verified_assets_publish_after_draft(self):
        result, calls = self.run_scenario("success")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertLess(calls.index("--method POST"), calls.index("release upload"))
        self.assertLess(calls.index("release upload"), calls.index("--method PATCH"))
        self.assertNotIn("--force", calls)
        self.assertNotIn("--clobber", calls)

    def test_untrusted_source_and_invalid_apk_never_create_draft(self):
        for scenario in ["fork", "duplicate", "signer", "abi", "beta", "existing_tag"]:
            with self.subTest(scenario=scenario):
                result, calls = self.run_scenario(scenario)
                self.assertNotEqual(result.returncode, 0)
                self.assertNotIn("--method POST", calls)

    def test_legacy_and_versioned_signer_formats_publish(self):
        digest = f"certificate SHA-256 digest: {SIGNER}"
        for output in [
            f"Signer #1 {digest}",
            f"V3.0 Signer: {digest}",
            f"Signer #1: {digest}",
            f"V3 Signer: {digest}\nV3.1 Signer: {digest}",
            f"V2 Signer: {digest}\nSource Stamp Signer: certificate SHA-256 digest: {'b' * 64}",
        ]:
            with self.subTest(output=output):
                result, calls = self.run_scenario("success", signer_output=output)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn("--method PATCH", calls)

    def test_unverified_or_conflicting_signers_never_create_draft(self):
        pinned = f"certificate SHA-256 digest: {SIGNER}"
        other = "certificate SHA-256 digest: " + "b" * 64
        for output, status in [
            (f"V2 Signer: {pinned}", 1),
            (f"Source Stamp Signer: {pinned}", 0),
            (f"V2 Signer: {pinned}\nV3.0 Signer: {other}", 0),
            (f"Signer #1 {pinned}\nSigner #2 {other}", 0),
            (f"V2 Signer: {pinned}\nUnknown Signer: {other}", 0),
            (f"V2 Signer: {pinned}\nV3.0 Signer: certificate SHA-256 digest: invalid", 0),
        ]:
            with self.subTest(output=output, status=status):
                result, calls = self.run_scenario(
                    "success", signer_output=output, signer_status=status,
                )
                self.assertNotEqual(result.returncode, 0)
                self.assertNotIn("--method POST", calls)

    def test_asset_digest_mismatch_leaves_draft_unpublished(self):
        result, calls = self.run_scenario("digest")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("--method POST", calls)
        self.assertNotIn("--method PATCH", calls)


if __name__ == "__main__":
    unittest.main()
