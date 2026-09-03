#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.12"
# ///

from __future__ import annotations

import json
import os
import shutil
import signal
import socket
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from collections.abc import Callable
from pathlib import Path


def available_port() -> int:
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        return int(listener.getsockname()[1])


def proxy_is_healthy(port: int) -> bool:
    try:
        with urllib.request.urlopen(
            f"http://127.0.0.1:{port}/healthz", timeout=0.1
        ) as response:
            return response.status == 200
    except (OSError, urllib.error.URLError):
        return False


def wait_for(predicate: Callable[[], bool], timeout: float = 10) -> bool:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if predicate():
            return True
        time.sleep(0.05)
    return predicate()


def write_executable(path: Path, source: str) -> None:
    path.write_text(source)
    path.chmod(0o755)


def fake_commands(directory: Path) -> None:
    write_executable(
        directory / "claude",
        """#!/usr/bin/env python3
import json
import os
import sys
import time

time.sleep(float(os.environ.get("FAKE_CLAUDE_SLEEP", "0")))
print(json.dumps({
    "args": sys.argv[1:],
    "api_key": os.environ.get("ANTHROPIC_API_KEY"),
    "auth_token": os.environ.get("ANTHROPIC_AUTH_TOKEN"),
    "base_url": os.environ.get("ANTHROPIC_BASE_URL"),
    "model": os.environ.get("ANTHROPIC_MODEL"),
}))
""",
    )
    write_executable(
        directory / "claude-codex",
        """#!/usr/bin/env python3
import os
import signal
import socket
from pathlib import Path

counter = Path(os.environ["FAKE_PROXY_STARTS"])
with counter.open("a") as starts:
    starts.write("start\\n")

listener = socket.socket()
listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
listener.bind(("127.0.0.1", int(os.environ["PORT"])))
listener.listen()

def stop(_signum, _frame):
    raise SystemExit(0)

signal.signal(signal.SIGTERM, stop)
while True:
    connection, _address = listener.accept()
    with connection:
        connection.recv(4096)
        connection.sendall(
            b"HTTP/1.1 200 OK\\r\\nContent-Type: application/json\\r\\n"
            b"Content-Length: 11\\r\\nConnection: close\\r\\n\\r\\n{\\\"ok\\\":true}"
        )
""",
    )


def remove_zellij_sessions(environment: dict[str, str]) -> None:
    socket_directory = Path(environment["ZELLIJ_SOCKET_DIR"])
    subprocess.run(
        ["zellij", "delete-all-sessions", "--force", "--yes"],
        env=environment,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    survivors = subprocess.run(
        ["pgrep", "-f", f"zellij --server {socket_directory}/"],
        capture_output=True,
        text=True,
        check=False,
    ).stdout.split()
    for raw_pid in survivors:
        try:
            os.kill(int(raw_pid), signal.SIGKILL)
        except (ProcessLookupError, ValueError):
            pass
    shutil.rmtree(socket_directory, ignore_errors=True)


def test_no_proxy_runs_claude_directly(
    wrapper: Path, environment: dict[str, str], start_counter: Path, port: int
) -> None:
    direct_environment = environment | {
        "ANTHROPIC_API_KEY": "direct-api-key",
        "ANTHROPIC_BASE_URL": "http://127.0.0.1:1",
    }
    completed = subprocess.run(
        [str(wrapper), "--no-proxy", "solo"],
        env=direct_environment,
        capture_output=True,
        text=True,
        check=False,
    )

    assert completed.returncode == 0, completed.stderr
    output = json.loads(completed.stdout)
    assert output["args"] == ["solo"]
    assert output["base_url"] is None
    assert output["api_key"] == "direct-api-key"
    assert not proxy_is_healthy(port)
    assert not start_counter.exists()

    conflicting = subprocess.run(
        [str(wrapper), "--no-proxy", "--proxy-dashboard"],
        env=environment,
        capture_output=True,
        text=True,
        check=False,
    )
    assert conflicting.returncode == 1
    assert "mutually exclusive" in conflicting.stderr


def test_concurrent_proxy_lifecycle(
    wrapper: Path, environment: dict[str, str], start_counter: Path, port: int
) -> None:
    first_environment = environment | {
        "ANTHROPIC_API_KEY": "stale-api-key",
        "ANTHROPIC_AUTH_TOKEN": "stale-auth-token",
        "FAKE_CLAUDE_SLEEP": "3",
    }
    second_environment = environment | {"FAKE_CLAUDE_SLEEP": "5"}
    first = subprocess.Popen(
        [str(wrapper), "first"],
        env=first_environment,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    second = subprocess.Popen(
        [str(wrapper), "--", "second"],
        env=second_environment,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )

    if not wait_for(lambda: proxy_is_healthy(port)):
        first.terminate()
        second.terminate()
        _first_stdout, first_stderr = first.communicate(timeout=5)
        _second_stdout, second_stderr = second.communicate(timeout=5)
        raise AssertionError(
            f"proxy did not become healthy:\n{first_stderr}\n{second_stderr}"
        )
    sessions = subprocess.run(
        ["zellij", "list-sessions", "--short", "--no-formatting"],
        env=environment,
        capture_output=True,
        text=True,
        check=True,
    )
    assert f"cc-proxy-{os.getuid()}-{port}" in sessions.stdout.splitlines()
    runtime_directory = (
        Path(environment["TMPDIR"])
        / f"cc-claude-code-proxy-{os.getuid()}-{port}"
    )
    assert (runtime_directory / "state.json").exists()
    first_stdout, first_stderr = first.communicate(timeout=5)
    assert first.returncode == 0, first_stderr
    assert proxy_is_healthy(port)
    assert second.poll() is None

    second_stdout, second_stderr = second.communicate(timeout=15)
    assert second.returncode == 0, second_stderr
    assert wait_for(lambda: not proxy_is_healthy(port))
    assert start_counter.read_text().splitlines() == ["start"]

    first_output = json.loads(first_stdout)
    second_output = json.loads(second_stdout)
    assert first_output["args"] == ["first"]
    assert second_output["args"] == ["--", "second"]
    assert first_output["base_url"] == f"http://127.0.0.1:{port}"
    assert first_output["api_key"] is None
    assert first_output["auth_token"] is None
    assert second_output["model"] is None


def test_crashed_last_wrapper_is_reaped(
    wrapper: Path, environment: dict[str, str], start_counter: Path, port: int
) -> None:
    crashed_environment = environment | {"FAKE_CLAUDE_SLEEP": "30"}
    crashed = subprocess.Popen(
        [str(wrapper), "crash"],
        env=crashed_environment,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )

    assert wait_for(lambda: proxy_is_healthy(port))
    os.killpg(crashed.pid, signal.SIGKILL)
    crashed.wait(timeout=5)

    if not wait_for(lambda: not proxy_is_healthy(port)):
        runtime_directory = (
            Path(environment["TMPDIR"]) / f"cc-claude-code-proxy-{os.getuid()}-{port}"
        )
        state_path = runtime_directory / "state.json"
        state = state_path.read_text() if state_path.exists() else "<missing>"
        supervisor_log_path = runtime_directory / "supervisor.log"
        supervisor_log = (
            supervisor_log_path.read_text() if supervisor_log_path.exists() else ""
        )
        proxy_pid_path = runtime_directory / "proxy.pid"
        proxy_pid = (
            proxy_pid_path.read_text() if proxy_pid_path.exists() else "<missing>"
        )
        sessions = subprocess.run(
            ["zellij", "list-sessions", "--short", "--no-formatting"],
            env=environment,
            capture_output=True,
            text=True,
            check=False,
        ).stdout
        processes = subprocess.run(
            ["lsof", "-nP", f"-iTCP:{port}", "-sTCP:LISTEN"],
            capture_output=True,
            text=True,
            check=False,
        ).stdout
        raise AssertionError(
            "supervisor did not stop proxy:\n"
            f"state={state}\nproxy_pid={proxy_pid}\n"
            f"starts={start_counter.read_text()}\n"
            f"sessions={sessions}\nprocesses={processes}\n{supervisor_log}"
        )
    assert start_counter.read_text().splitlines() == ["start", "start"]


def main() -> None:
    repository = Path(__file__).resolve().parents[1]
    wrapper = repository / "bin" / "cld"
    with tempfile.TemporaryDirectory(prefix="cc-test-") as raw_directory:
        directory = Path(raw_directory)
        commands = directory / "bin"
        commands.mkdir()
        fake_commands(commands)
        port = available_port()
        start_counter = directory / "proxy-starts"
        environment = os.environ.copy()
        for variable in (
            "ANTHROPIC_API_KEY",
            "ANTHROPIC_AUTH_TOKEN",
            "ANTHROPIC_BASE_URL",
            "ANTHROPIC_MODEL",
        ):
            environment.pop(variable, None)
        environment.update(
            {
                "PATH": f"{commands}:{environment['PATH']}",
                "PORT": str(port),
                "TMPDIR": str(directory),
                "FAKE_PROXY_STARTS": str(start_counter),
                "ZELLIJ_SOCKET_DIR": f"/tmp/cc-zellij-test-{os.getpid()}",
            }
        )

        try:
            test_no_proxy_runs_claude_directly(
                wrapper, environment, start_counter, port
            )
            test_concurrent_proxy_lifecycle(wrapper, environment, start_counter, port)
            test_crashed_last_wrapper_is_reaped(
                wrapper, environment, start_counter, port
            )
        finally:
            remove_zellij_sessions(environment)

    print("cld wrapper checks passed")


if __name__ == "__main__":
    main()
