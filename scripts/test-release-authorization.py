"""Offline release-authorization contract tests with real Git history.

The gh stub supplies the post-jq API output. These tests exercise the shell
gate, not GitHub's availability or repository branch-protection settings.
"""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


GATE = Path(__file__).resolve().with_name("check-release-authorization.sh")
REPO = "turlamai/movebit"
REVIEWER = "independent-reviewer"
AUTHOR = "release-author"

GH_STUB = """#!/usr/bin/env python3
import os
import sys

args = sys.argv[1:]
if not args or args[0] != "api":
    sys.exit(2)
endpoint = next((item for item in args[1:] if not item.startswith("--")), "")
fail = os.environ.get("FIXTURE_API_FAIL", "")
if endpoint == f"repos/{os.environ['GH_REPO']}/commits/{os.environ['GITHUB_SHA']}/pulls?per_page=100":
    if fail == "pulls":
        sys.exit(1)
    print(os.environ["FIXTURE_ROWS"], end="")
elif endpoint == f"repos/{os.environ['GH_REPO']}/pulls/42/files?per_page=100":
    if fail == "files":
        sys.exit(1)
    print(os.environ["FIXTURE_FILES"], end="")
elif endpoint == f"repos/{os.environ['GH_REPO']}/pulls/42":
    if fail == "metadata":
        sys.exit(1)
    print(os.environ["FIXTURE_METADATA"], end="")
elif endpoint == f"repos/{os.environ['GH_REPO']}/pulls/42/reviews?per_page=100":
    if fail == "reviews":
        sys.exit(1)
    print(os.environ["FIXTURE_REVIEWS"], end="")
else:
    sys.exit(2)
"""


class ReleaseAuthorizationTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.git("init", "-q")
        self.git("config", "user.email", "fixture@example.invalid")
        self.git("config", "user.name", "Release fixture")
        self.version = self.root / "VERSION"
        self.version.write_text("0.1.3\n")
        self.git("add", "VERSION")
        self.git("commit", "-qm", "previous release")
        self.version.write_text("0.1.4\n")
        self.git("add", "VERSION")
        self.git("commit", "-qm", "release bump")
        self.sha = self.git("rev-parse", "HEAD")
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        gh = bin_dir / "gh"
        gh.write_text(GH_STUB)
        gh.chmod(0o755)
        self.env = os.environ.copy()
        self.env.update({
            "PATH": str(bin_dir) + os.pathsep + self.env["PATH"],
            "GH_REPO": REPO,
            "GITHUB_SHA": self.sha,
            "FIXTURE_ROWS": self.row(),
            "FIXTURE_FILES": "VERSION\nrivet.rktd\nCHANGELOG.md\n",
            "FIXTURE_METADATA": f"{self.sha}\t{AUTHOR}\n",
            "FIXTURE_REVIEWS": self.review(REVIEWER, "APPROVED", self.sha),
            "FIXTURE_API_FAIL": "",
        })

    def git(self, *args):
        return subprocess.check_output(["git", *args], cwd=self.root, text=True).strip()

    def row(self, number="42", sha=None, target="main", branch="release/v0.1.4", repo=REPO):
        return "\t".join((number, sha or self.sha, target, branch, repo)) + "\n"

    def review(self, user, state, commit=None, submitted="2026-12-12T12:00:00Z"):
        return "\t".join((user, state, submitted, commit or self.sha)) + "\n"

    def gate(self, **changes):
        return subprocess.run(
            ["bash", str(GATE), "VERSION"], cwd=self.root,
            env={**self.env, **changes}, text=True, capture_output=True,
        )

    def rejects(self, **changes):
        result = self.gate(**changes)
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertNotIn("Authorized release PR", result.stdout)

    def test_exact_release_merge_with_current_approval(self):
        result = self.gate()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("approved by a non-author reviewer", result.stdout)

    def test_unrelated_associated_pr_is_ignored(self):
        result = self.gate(FIXTURE_ROWS=self.row(number="99", branch="feature") + self.row())
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_no_merged_pr(self):
        self.rejects(FIXTURE_ROWS="")

    def test_wrong_merge_commit(self):
        self.rejects(FIXTURE_ROWS=self.row(sha="a" * 40))

    def test_wrong_target(self):
        self.rejects(FIXTURE_ROWS=self.row(target="develop"))

    def test_wrong_release_branch(self):
        self.rejects(FIXTURE_ROWS=self.row(branch="release/v0.1.3"))

    def test_fork(self):
        self.rejects(FIXTURE_ROWS=self.row(repo="fork/movebit"))

    def test_ambiguous_matching_pr(self):
        self.rejects(FIXTURE_ROWS=self.row() + self.row(number="43"))

    def test_version_not_in_pr_files(self):
        self.rejects(FIXTURE_FILES="rivet.rktd\nVERSION.old\n")

    def test_no_actual_version_change(self):
        self.git("commit", "--allow-empty", "-qm", "not a version bump")
        sha = self.git("rev-parse", "HEAD")
        self.rejects(GITHUB_SHA=sha, FIXTURE_ROWS=self.row(sha=sha))

    def test_pr_api_failure(self):
        self.rejects(FIXTURE_API_FAIL="pulls")

    def test_file_api_failure(self):
        self.rejects(FIXTURE_API_FAIL="files")

    def test_nonstable_version(self):
        self.version.write_text("0.1.4-rc.1\n")
        self.rejects()

    def test_missing_approval(self):
        self.rejects(FIXTURE_REVIEWS="")

    def test_self_approval_is_not_authorization(self):
        self.rejects(FIXTURE_REVIEWS=self.review(AUTHOR, "APPROVED"))

    def test_stale_approval_does_not_cover_current_head(self):
        self.rejects(FIXTURE_REVIEWS=self.review(REVIEWER, "APPROVED", "a" * 40))

    def test_later_changes_requested_supersedes_approval(self):
        reviews = self.review(REVIEWER, "APPROVED", submitted="2026-12-12T12:00:00Z")
        reviews += self.review(REVIEWER, "CHANGES_REQUESTED", submitted="2026-12-12T13:00:00Z")
        self.rejects(FIXTURE_REVIEWS=reviews)

    def test_later_approval_supersedes_changes_requested(self):
        reviews = self.review(REVIEWER, "CHANGES_REQUESTED", submitted="2026-12-12T12:00:00Z")
        reviews += self.review(REVIEWER, "APPROVED", submitted="2026-12-12T13:00:00Z")
        result = self.gate(FIXTURE_REVIEWS=reviews)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_review_api_failure(self):
        self.rejects(FIXTURE_API_FAIL="reviews")

    def test_metadata_api_failure(self):
        self.rejects(FIXTURE_API_FAIL="metadata")


if __name__ == "__main__":
    unittest.main(verbosity=2)
