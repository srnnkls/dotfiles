# /// script
# requires-python = ">=3.12"
# dependencies = ["pytest>=8"]
# ///

import importlib.machinery
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import tomllib
import pytest


path = Path(__file__).resolve().parents[1] / "bin/phora-shadow"
loader = importlib.machinery.SourceFileLoader("shadow", str(path))
spec = importlib.util.spec_from_loader(loader.name, loader)
shadow = importlib.util.module_from_spec(spec)
sys.modules[loader.name] = shadow
loader.exec_module(shadow)


def test_confinement():
    with tempfile.TemporaryDirectory(
        prefix="phora-shadow-", dir="/private/tmp"
    ) as directory:
        root = Path(directory)
        with pytest.raises(ValueError, match="dedicated"):
            shadow.sandbox_profile(Path.home())
        profile = shadow.sandbox_profile(root)
        inside = root / "inside"
        outside = root.parent / (root.name + "-outside")
        escape = root / "escape"
        escape.symlink_to(root.parent, target_is_directory=True)
        for destination, allowed in [
            (inside, True),
            (outside, False),
            (escape / outside.name, False),
        ]:
            result = subprocess.run(
                [
                    "/usr/bin/sandbox-exec",
                    "-p",
                    profile,
                    "/usr/bin/touch",
                    str(destination),
                ],
                capture_output=True,
            )
            assert (result.returncode == 0) == allowed, str(destination)
        assert inside.exists() and not outside.exists()
        network = subprocess.run(
            [
                "/usr/bin/sandbox-exec",
                "-p",
                profile,
                sys.executable,
                "-I",
                "-B",
                "-c",
                "import errno,socket,sys; s=socket.socket(); result=s.connect_ex(('127.0.0.1',9)); "
                "sys.exit(0 if result in (errno.EPERM,errno.EACCES) else 1)",
            ],
            capture_output=True,
        )
        assert network.returncode == 0, "The shadow policy must deny network access"
        with pytest.raises(ValueError, match="escapes"):
            shadow.confined(escape / outside.name, root)


def test_comparison_detects_drift():
    with tempfile.TemporaryDirectory(
        prefix="phora-shadow-", dir="/private/tmp"
    ) as directory:
        root = Path(directory)
        original, copy = root / "original", root / "copy"
        original.mkdir()
        copy.mkdir()
        (original / "config").write_text("editor=emacs\n")
        (original / "other").write_text("editor=emacs\n")
        (original / "active").symlink_to("config")
        roots, copies = {"dotfiles": original}, {"dotfiles": copy}
        shadow.snapshot(original, roots, copies, set())
        before = shadow.inventory(original, roots)
        assert shadow.differences(before, shadow.inventory(copy, copies)) == []
        (copy / "config").write_text("editor=vi\n")
        assert any(
            item["category"] == "content"
            for item in shadow.differences(before, shadow.inventory(copy, copies))
        )
        (copy / "config").write_text("editor=emacs\n")
        (copy / "config").chmod(0o700)
        assert any(
            item["category"] == "mode"
            for item in shadow.differences(before, shadow.inventory(copy, copies))
        )
        (copy / "active").unlink()
        (copy / "active").symlink_to(copy / "other")
        assert any(
            item["category"] == "link-target"
            for item in shadow.differences(before, shadow.inventory(copy, copies))
        )
        (copy / "other").unlink()
        assert any(
            item["category"] == "kind"
            for item in shadow.differences(before, shadow.inventory(copy, copies))
        )
        assert shadow.inventory(original, roots) == before


def test_probe_overlay_preserves_deployment_bindings():
    with tempfile.TemporaryDirectory(
        prefix="phora-shadow-", dir="/private/tmp"
    ) as directory:
        root = Path(directory)
        source = root / "source"
        source.mkdir()
        (source / ".zshrc").write_text("shell\n")
        (source / "agents").mkdir()
        manifest = tomllib.loads("""
version = 1
[sources.dotfiles]
path = "."
deploy = "link"
[sources.tropos]
path = "~/projects/tropos"
deploy = "link"
[sources.fas]
path = "./.tropos"
root = "rules/fas"
deploy = "link"
[targets.home]
path = "~"
sources.shell = { source = "dotfiles", take = [".zshrc"], collapse = false }
[targets.claude]
path = "~/.claude"
sources.agents = { source = "tropos", take = ["agents/**"], collapse = true }
""")
        override = tomllib.loads(
            shadow.overlay(
                manifest,
                root,
                {"dotfiles": source, "tropos": Path.home() / "projects/tropos"},
                {"dotfiles": root / "snapshot", "tropos": root / "tropos"},
            )
        )
        assert override["targets"]["home"]["path"] == str(root / "home")
        assert override["targets"]["claude"]["path"] == str(root / "home/.claude")
        assert override["sources"]["dotfiles"]["path"] == str(root / "snapshot")
        assert override["sources"]["tropos"]["path"] == str(root / "tropos")
        assert override["sources"]["tropos"]["deploy"] == "link"
        assert override["sources"]["fas"]["path"] == str(root / "tropos")
        assert override["sources"]["fas"]["root"] == "rules/fas"
        for name, target in manifest["targets"].items():
            assert override["targets"][name]["sources"] == target["sources"]
        assert manifest["targets"]["home"]["sources"]["shell"]["take"] == [".zshrc"]


def test_program_mappings_keep_live_paths_separate(tmp_path):
    reference = tmp_path / "dotfiles"
    (reference / ".dotter").mkdir(parents=True)
    cases = [
        (".config/codex/config.toml", ".codex/config.toml"),
        (".config/launchd/example.plist", "Library/LaunchAgents/example.plist"),
        (
            ".config/iterm2/autolaunch/cwd.py",
            ".config/iterm2/AppSupport/Scripts/AutoLaunch/cwd.py",
        ),
        ("bin/e", ".local/bin/e"),
    ]
    for source, _ in cases:
        path = reference / source
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("fixture\n")
    (reference / ".dotter/global.toml").write_text(
        "[programs.files]\n"
        + "\n".join(f'"{source}" = "~/{destination}"' for source, destination in cases)
        + '\n[tropos.files]\n"absent-legacy-source" = "~/.claude/skills"\n'
    )
    (reference / ".dotter/local.toml").write_text('packages = ["programs", "tropos"]\n')

    items = shadow.mappings(reference, tmp_path / "home")

    assert [item.reference_destination for item in items] == [
        destination for _, destination in cases
    ]
    assert [item.destination for item in items] == [
        ".codex/config.toml",
        ".config/launchd/example.plist",
        ".config/iterm2/autolaunch/cwd.py",
        ".local/bin/e",
    ]
    assert all(item.package == "programs" for item in items)


def test_whole_claude_source_includes_files_beyond_dotter(tmp_path):
    reference = tmp_path / "dotfiles"
    (reference / ".dotter").mkdir(parents=True)
    (reference / ".dotter/global.toml").write_text(
        '[claude.files]\n".claude/settings.json" = "~/.claude/settings.json"\n'
    )
    (reference / ".dotter/local.toml").write_text('packages = ["claude"]\n')
    paths = [
        "settings.json",
        "constitution.md",
        "rules/language.md",
        "skills/local/SKILL.md",
    ]
    for name in paths:
        source = reference / ".claude" / name
        source.parent.mkdir(parents=True, exist_ok=True)
        source.write_text("fixture\n")

    items = shadow.mappings(reference, tmp_path / "home")

    assert {item.destination for item in items} == {f".claude/{name}" for name in paths}
    assert all(item.origin == "source" for item in items)


def test_local_deployment_selects_targets_and_overrides_checkout(tmp_path):
    shared = tmp_path / "phora.toml"
    local = tmp_path / "phora.local.toml"
    shared.write_text("""
[sources]
shell = { path = ".", include = [".zshrc"], deploy = "link" }
editor = { path = ".", root = ".config/editor", deploy = "link" }
fas = { repo = "example/rules", root = "rules/fas", deploy = "link" }
""")
    local.write_text("""
[sources.fas]
path = "~/projects/rules"
[targets.shell]
path = "~"
sources = ["shell"]
""")

    manifest = shadow.load_manifest(shared, local)

    assert "targets" not in shadow.load_toml(shared)
    assert list(manifest["targets"]) == ["shell"]
    assert manifest["sources"]["fas"]["path"] == "~/projects/rules"
    assert manifest["sources"]["fas"]["root"] == "rules/fas"


def test_dotter_comparison_keeps_local_bindings_in_combined_targets():
    manifest = {
        "sources": {name: {} for name in ("claude", "tropos", "henia")},
        "targets": {
            "tropos": {"phase": "prepare", "path": ".tropos", "imports": ["tropos"]},
            "claude": {
                "path": "~/.claude",
                "sources": {
                    "claude": {"collapse": False},
                    "henia": {"take": [{"claude/": "."}], "collapse": False},
                },
            },
        },
    }
    projection = shadow.dotfiles_projection(manifest)
    assert set(projection["sources"]) == {"claude"}
    assert projection["targets"] == {
        "claude": {
            "path": "~/.claude",
            "sources": {"claude": {"collapse": False}},
        }
    }
    assert manifest["targets"]["tropos"]["imports"] == ["tropos"]
    assert "hooks" not in shadow.dotfiles_projection(
        manifest | {"hooks": {"pre_sync": "generate artifacts", "post_sync": "test artifacts"}}
    )


if __name__ == "__main__":
    raise SystemExit(pytest.main([__file__, "-q", "-p", "no:cacheprovider"]))
