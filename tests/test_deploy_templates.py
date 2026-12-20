"""The installer scripts, run with --dry-run: the service files they would write are checked, and
nothing is installed. Needs a POSIX sh."""

import configparser
import plistlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parent.parent / "deploy" / "bootstrap.sh"
posix = pytest.mark.skipif(
    sys.platform == "win32" or not shutil.which("sh"), reason="needs a POSIX sh")


def dry_run(tmp_path, os_name, *args):
    home = tmp_path / "home with space"
    home.mkdir(exist_ok=True)
    env = {"PATH": "/usr/bin:/bin", "HOME": str(home), "GAMEDAY_OS": os_name,
           "XDG_CONFIG_HOME": str(home / ".config")}
    p = subprocess.run(["sh", str(SCRIPT), "--dry-run", "--version", "v1.2.3", *args],
                       env=env, capture_output=True, text=True, timeout=60)
    return p, home


def service_file(out: str) -> str:
    return out.split("----- begin service file -----\n")[1].split("----- end service file -----")[0]


@posix
def test_macos_plist_is_valid_and_has_no_leftover_placeholders(tmp_path):
    p, home = dry_run(tmp_path, "Darwin")
    assert p.returncode == 0, p.stderr
    plist = plistlib.loads(service_file(p.stdout).encode())
    assert plist["Label"] == "com.gameday-lights"
    assert plist["ProgramArguments"] == [
        "/usr/bin/caffeinate", "-i", str(home / ".local/bin/gameday-lights"), "run"]
    assert plist["RunAtLoad"] is True and plist["KeepAlive"] == {"SuccessfulExit": False}
    assert plist["StandardOutPath"] == str(home / "Library/Logs/gameday-lights.log")
    assert "$" not in service_file(p.stdout)


@posix
def test_linux_unit_is_valid(tmp_path):
    p, home = dry_run(tmp_path, "Linux")
    assert p.returncode == 0, p.stderr
    text = service_file(p.stdout)
    assert text.startswith("# managed by gameday-lights bootstrap.sh")
    unit = configparser.ConfigParser(strict=False)
    unit.optionxform = str
    unit.read_string(text)
    assert unit["Service"]["ExecStart"] == f"{home}/.local/bin/gameday-lights run"
    assert unit["Install"]["WantedBy"] == "default.target"
    assert "%h" not in text and "$" not in text and "WorkingDirectory" not in text


@posix
def test_dry_run_installs_the_release_wheel_and_changes_nothing(tmp_path):
    p, home = dry_run(tmp_path, "Linux")
    assert ("gameday-lights @ https://github.com/notoriousWRG/gameday-lights/releases/download/"
            "v1.2.3/gameday_lights-1.2.3-py3-none-any.whl") in p.stdout
    assert "nothing was changed" in p.stdout
    assert list(home.iterdir()) == []


@posix
def test_no_service_skips_the_service_file(tmp_path):
    p, _ = dry_run(tmp_path, "Linux", "--no-service")
    assert p.returncode == 0 and "begin service file" not in p.stdout


@posix
def test_bad_version_and_bad_option_are_refused(tmp_path):
    home = tmp_path
    env = {"PATH": "/usr/bin:/bin", "HOME": str(home)}
    bad = subprocess.run(["sh", str(SCRIPT), "--dry-run", "--version", "latest"],
                         env=env, capture_output=True, text=True)
    assert bad.returncode == 1 and "version must look like" in bad.stderr
    odd = subprocess.run(["sh", str(SCRIPT), "--nope"], env=env, capture_output=True, text=True)
    assert odd.returncode == 2


@posix
def test_uninstall_dry_run_keeps_data(tmp_path):
    p, home = dry_run(tmp_path, "Darwin", "--uninstall")
    assert p.returncode == 0, p.stderr
    assert "Your settings and history were kept" in p.stdout
    assert str(home / "Library/Application Support/gameday-lights") in p.stdout


PS1 = SCRIPT.with_name("bootstrap.ps1")
FIREWALL_NOTE = SCRIPT.parent / "windows" / "README-firewall.md"


def test_windows_script_is_plain_ascii():
    # Windows PowerShell 5.1 reads a file without a byte-order mark in the local code page
    PS1.read_bytes().decode("ascii")


def test_windows_script_has_the_card_features():
    text = PS1.read_text()
    for needle in ("Register-ScheduledTask", "-AtLogOn", "-RunLevel Limited", "-RestartCount",
                   "-WindowStyle Hidden", "[switch]$DryRun", "[switch]$Uninstall", "[switch]$Purge",
                   "uv tool install --force --python 3.12", "gameday_lights-", "-py3-none-any.whl",
                   "init", "Tls12", "Private networks"):
        assert needle in text, needle
    # the same repo as the Mac script
    assert "notoriousWRG/gameday-lights" in text
    assert "-Version v0.2.0" in text


def test_windows_script_never_exits_the_users_shell_or_needs_admin():
    text = PS1.read_text()
    # `exit` under `irm | iex` would close the user's PowerShell window
    assert not [ln for ln in text.splitlines() if ln.strip().startswith("exit")]
    # uv's own installer has an `exit 1`; it must run in a child process, never piped into iex
    code = "\n".join(ln for ln in text.splitlines() if not ln.lstrip().startswith("#"))
    assert not re.search(r"\|\s*(Invoke-Expression|iex)\b", code, re.IGNORECASE)
    assert "powershell.exe -NoProfile -ExecutionPolicy Bypass -File" in text
    assert "RunAs" not in text and "-Verb" not in text and "RunLevel Highest" not in text


def test_windows_script_keeps_a_log_and_names_antivirus_when_files_vanish():
    text = PS1.read_text()
    # a log that survives a closed window, stopped again so it never records later commands
    assert "Start-Transcript" in text and "Stop-Transcript" in text
    assert "gameday-install.log" in text
    assert "finally" in text
    # every download / installed program is checked, and the hint names where to look
    assert text.count("Test-FileThere ") >= 2
    for needle in ("Protection history", "Get-MpThreatDetection", "winget install astral-sh.uv"):
        assert needle in text, needle
    # native programs run through the wrapper, so stderr lines cannot abort the script
    assert "Invoke-Native uv tool install" in text
    assert "Invoke-Native powershell.exe" in text


def test_windows_docs_have_the_manual_path():
    text = (Path(__file__).resolve().parents[1] / "docs" / "install-windows.md").read_text()
    assert "winget install astral-sh.uv" in text
    assert "gameday-install.log" in text and "Protection history" in text


def test_windows_script_parses_when_powershell_is_available(tmp_path):
    pwsh = shutil.which("pwsh") or shutil.which("powershell")
    if not pwsh:
        pytest.skip("no PowerShell here; the script is only checked as text")
    parse = ("$e=$null; [void][System.Management.Automation.Language.Parser]::ParseFile("
             f"'{PS1}',[ref]$null,[ref]$e); if($e){{$e|%{{$_.Message}}; exit 1}}")
    p = subprocess.run([pwsh, "-NoProfile", "-Command", parse], capture_output=True, text=True)
    assert p.returncode == 0, p.stdout + p.stderr


def test_windows_firewall_note_says_private_networks():
    text = FIREWALL_NOTE.read_text()
    assert "Private networks" in text and "38899" in text
