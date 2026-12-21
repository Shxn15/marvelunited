"""Repeat the actual editor save and Auto-Sync startup in the dedicated Windows CI clone."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT", "godot")
PROJECT = ROOT / "project.godot"
ORIGINAL = PROJECT.read_bytes()


def clean():
    assert PROJECT.read_bytes() == ORIGINAL, "project.godot changed after editor exit"
    state = subprocess.check_output(
        ["git", "-C", ROOT, "status", "--porcelain"], text=True
    ).strip()
    assert not state, state


def editor(flags):
    cmd = [GODOT, "--editor", "--path", ROOT, *flags, "--",
           "--mu-project-save-verify", "--mu-sync-verify"]
    print("Editor launch:", " ".join(map(str, cmd)), flush=True)
    with subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          encoding="utf-8", errors="replace") as process:
        timed_out = False
        try:
            output, _ = process.communicate(timeout=120)
        except subprocess.TimeoutExpired:
            timed_out = True
            # The Godot console launcher may have a child editor process.
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(process.pid)],
                           capture_output=True, check=False)
            output, _ = process.communicate(timeout=15)
        print(output, flush=True)
        clean()
        if (not timed_out and process.returncode == 0
                and "MU_PROJECT_SAVE_OK" in output and "MU_AUTO_SYNC_OK" in output
                and "SCRIPT ERROR:" not in output and "MU_AUTO_SYNC_FAILED" not in output):
            return True
        if not flags or "--headless" not in flags:
            lowered = output.lower()
            graphics_error = any(word in lowered for word in
                                 ("vulkan", "opengl", "d3d12", "direct3d", "display driver",
                                  "rendering device", "create window", "graphics driver"))
            # Only skip GUI coverage when the editor itself could not initialize.
            if ("MU Studio" not in output and "SCRIPT ERROR:" not in output
                    and (graphics_error or timed_out)):
                return False
        raise AssertionError("Editor save or Auto-Sync verification failed")


if __name__ == "__main__":
    assert os.name == "nt", "Run in the dedicated Windows CI clone"
    clean()
    for _ in range(2):
        assert editor(["--headless"])
    print("MU_EDITOR_ROUNDTRIP_OK · two headless editor saves", flush=True)
    for flags in ([], ["--rendering-method", "gl_compatibility"]):
        if editor(flags):
            assert editor(flags), "Second graphical launch failed"
            print("MU_GUI_ROUNDTRIP_OK · two graphical editor saves", flush=True)
            break
    else:
        print("MU_GUI_ROUNDTRIP_UNAVAILABLE · CI runner could not initialize a graphical editor",
              flush=True)
