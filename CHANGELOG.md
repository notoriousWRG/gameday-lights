# Changelog

One section per release, newest first. The section for a version is its GitHub Release notes,
so write it for the person updating: what changed for them, and anything they must do.

## 0.1.0rc3 (2026-12-19)

Third release candidate. Fixes the Windows installer, which closed the PowerShell window partway
through on its first real test. Same app as 0.1.0 below. If you tried rc2 on Windows, run the
new line from the Windows install page.

- Windows installer: no longer closes the window when installing uv (uv's own installer was
  being run in a way that made any error close the window).
- Windows installer: keeps a log of the run at `%TEMP%\gameday-install.log`, says plainly when
  antivirus may have removed a file, and the install page now has manual recovery steps.
- A new test installs from scratch on a Windows computer without uv, the way the install page
  says to.

## 0.1.0rc2 (2026-12-02)

Second release candidate. Adds the Windows installer; try it on a first Windows computer before
anyone else gets it. Same app as 0.1.0 below.

- Installer for Windows (`bootstrap.ps1`): one line in PowerShell, no administrator needed. It
  sets the app to start when you log in. Rerun it to update.
- The installers, updates and uninstall are now tested on Windows, macOS and Linux for every
  change.
- Plainer "line it up with your TV" guide.

## 0.1.0rc1 (2026-11-15)

Release candidate for 0.1.0, to try the installer on a first computer before anyone else gets
it. Same contents as 0.1.0 below.

## 0.1.0 (unreleased)

First packaged release.

- Follows NFL and NHL teams through ESPN and flashes a smart bulb in team colors on a score,
  after a delay that matches a streamed TV picture.
- Web page on your home network: Teams, Bulbs, Lights, Effects, Calibrate, Settings, Advanced
  and Diagnostics.
- WiZ bulbs and Govee bulbs and strips (including chase effects).
- Calibrate screen with practice mode, to measure how far your stream trails live.
- Diagnostics tab with a "copy for text message" button, an optional heartbeat ping and
  optional failure messages (webhook or email).
- `gameday-lights init` and `doctor`, and a per-user data folder on each OS.
- Installer for macOS and Linux (`bootstrap.sh`) and for Windows (`bootstrap.ps1`); rerun it to update.
