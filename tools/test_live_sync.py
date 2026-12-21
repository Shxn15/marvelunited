"""Exercise the actual GDScript transport against local Git repositories, never GitHub."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GIT = shutil.which("git")
GODOT = os.environ.get("GODOT", "godot")
BRANCH = "codex/live-test"


def git(folder, *args):
    return subprocess.check_output(
        [GIT, "-C", folder, "-c", "user.name=Studio Test", "-c", "user.email=test@example.org",
         "-c", "commit.gpgsign=false", *args], text=True, stderr=subprocess.STDOUT
    ).strip()


def test(base):
    remote, local = base / "origin", base / "test copy"
    remote.mkdir()
    git(remote, "init", "-b", BRANCH)
    (remote / ".gitignore").write_text("ignored.txt\n")
    git(remote, "add", ".gitignore")

    def commit(folder, name, content):
        (folder / name).write_text(content)
        git(folder, "add", "-f", name)
        git(folder, "commit", "-m", content)
        return git(folder, "rev-parse", "HEAD")

    initial = commit(remote, "scene.txt", "before")
    git(base, "clone", "--single-branch", "--depth", "1", "--no-tags",
        "-b", BRANCH, remote.as_uri(), local)
    marker = local / ".git/mu-live-v1"

    def probe(mode="auto", expected="stop"):
        command = [GODOT, "--headless", "--path", ROOT, "--script", "res://tools/sync_probe.gd",
                   "--", local.as_posix(), GIT, remote.as_uri().replace("%", "__PERCENT__"), mode]
        run = subprocess.run(command, capture_output=True, timeout=60, encoding="utf-8")
        assert run.returncode == 0 and "SCRIPT ERROR" not in run.stderr, run.stderr
        row = next(line for line in run.stdout.splitlines() if line.startswith("MU_RESULT "))
        result = json.loads(row.split(" ", 1)[1])
        assert expected in result, result
        print(mode, expected, result[expected])
        return result

    probe()
    marker.write_text(BRANCH + "\r\n")
    assert probe(expected="target")["target"] == initial
    update = commit(remote, "scene.txt", "second")
    assert probe("fetch", "target")["target"] == update
    assert git(local, "rev-parse", "HEAD") == initial
    assert (local / "scene.txt").read_text() == "before"
    probe("edit")
    assert (local / "scene.txt").read_text() == "unsaved local work"
    git(local, "add", "scene.txt")
    probe()
    git(local, "restore", "--staged", "--worktree", "scene.txt")
    (local / "new.txt").write_text("personal")
    probe()
    (local / "new.txt").unlink()
    git(local, "switch", "-c", "daniel-development")
    probe()
    assert git(local, "rev-parse", "HEAD") == initial
    git(local, "switch", BRANCH)
    git(local, "remote", "set-url", "origin", base.as_uri())
    probe()
    git(local, "remote", "set-url", "origin", remote.as_uri())
    (local / ".git/rebase-merge").mkdir()
    probe()
    (local / ".git/rebase-merge").rmdir()
    assert probe(expected="head")["head"] == update
    assert (local / "scene.txt").read_text() == "second"
    remote.rename(base / "offline")
    probe(expected="retry")
    (base / "offline").rename(remote)
    commit(remote, "ignored.txt", "newly tracked")
    (local / "ignored.txt").write_text("mine")
    probe()
    assert (local / "ignored.txt").read_text() == "mine"
    (local / "ignored.txt").unlink()
    commit(remote, "project.godot", "new settings")
    assert probe(expected="head")["restart"]
    # Project settings are still tracked, even if an editor may serialize them.
    settings_head = commit(remote, "project.godot", '[display]\nwindow/size/viewport_width=1600')
    assert probe(expected="head")["head"] == settings_head
    incoming = commit(remote, "project.godot", '[display]\nwindow/size/viewport_width=1920')
    project_file = local / "project.godot"
    personal = b'[display]\nwindow/size/viewport_width=1280\n'
    project_file.write_bytes(personal)
    assert "project.godot" in probe()["stop"]
    git(local, "add", "project.godot")
    assert "project.godot" in probe()["stop"]
    assert project_file.read_bytes() == personal
    assert git(local, "rev-parse", "HEAD") == settings_head
    git(local, "restore", "--staged", "--worktree", "project.godot")
    assert probe(expected="head")["head"] == incoming
    print("MU_PROJECT_EDITS_PROTECTED")
    unique = commit(local, "local.txt", "mine")
    commit(remote, "scene.txt", "diverged")
    probe()
    assert git(local, "rev-parse", "HEAD") == unique
    assert git(local, "rev-parse", "daniel-development") == initial
    print("LIVE_SYNC_OK")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="mu_live_") as directory:
        result = subprocess.run(
            [GODOT, "--headless", "--path", ROOT, "--script", "res://tools/sync_path_probe.gd",
             "--", Path(directory).as_posix()], capture_output=True, timeout=30, encoding="utf-8"
        )
        assert result.returncode == 0 and "MU_SYNC_PATHS_OK" in result.stdout, result.stdout + result.stderr
        print("MU_SYNC_PATHS_OK")
        test(Path(directory))
