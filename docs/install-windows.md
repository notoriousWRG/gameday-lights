# Install on Windows

This takes about 5 minutes. You don't need to be an administrator, and nothing is installed
system-wide.

!!! warning "Pre-release"
    Version 0.1.0 isn't out yet, so the normal line below won't work yet. If you're trying the
    pre-release, use the line under *Pre-release install* instead.

!!! note "Not yet tested on a real PC"
    The Windows installer has been written but not yet run on a Windows computer. If something
    in these steps doesn't match what you see, that's useful to know: see
    [When something is wrong](troubleshooting.md).

## Before you start

1. **Put the bulb on your Wi-Fi** with its own phone app (WiZ or Govee). It must be on the
   same network as the PC. WiZ and Govee bulbs only use the **2.4 GHz** band.
2. **Turn on local control** in that app:
    - **WiZ:** in the WiZ app, open Settings > Security and turn **off** "only allow verified
      controls".
    - **Govee:** in the Govee app, open the device's settings and turn on **LAN Control**.
3. Make sure the PC will be **on during games** and not asleep. Windows sleeps by default:
   Settings > System > Power > set "When plugged in, put my device to sleep after" to **Never**.
4. Set your Wi-Fi to a **Private network** (Settings > Network & internet > Wi-Fi > your
   network > Network profile type > **Private**). Windows blocks most local traffic on Public
   networks.

## Install

1. Open **PowerShell**: press the `Windows` key, type `PowerShell`, press `Enter`.
2. Paste this line and press `Enter`:

    ```powershell
    irm https://github.com/notoriousWRG/gameday-lights/releases/latest/download/bootstrap.ps1 | iex
    ```

3. Wait. It prints each step as it goes: it installs a small helper called uv, installs
   Gameday Lights, creates your settings and sets the app to start whenever you log in.

When it finishes, a browser window opens on your Gameday Lights page. That's the app.

??? note "Pre-release install"
    ```powershell
    & ([scriptblock]::Create((irm https://github.com/notoriousWRG/gameday-lights/releases/download/v0.1.0rc2/bootstrap.ps1))) -Version v0.1.0rc2
    ```

    To remove a pre-release:

    ```powershell
    & ([scriptblock]::Create((irm https://github.com/notoriousWRG/gameday-lights/releases/download/v0.1.0rc2/bootstrap.ps1))) -Uninstall
    ```

### If Windows asks about the network

Windows may show **"Windows Defender Firewall has blocked some features of this app"**.
Choose **Private networks** (leave Public unticked) and click **Allow access**. Gameday Lights
needs that to talk to your bulb. If you missed it:

1. Open **Windows Security > Firewall & network protection > Allow an app through firewall**.
2. Click **Change settings**, find **Python** (or **Gameday Lights**) and tick **Private**.

## Check that it's running

- The page at <http://127.0.0.1:8787/> loads. Bookmark it.
- Open the **Diagnostics** tab. It shows the version and whether your bulb answers.

To check from PowerShell as well:

```powershell
& "$env:USERPROFILE\.local\bin\gameday-lights.exe" doctor
```

Each line starts with `ok`, `warn` or `FAIL`. A `warn` that port 8787 is "already in use" just
means the app is already running. That's good.

## What happens next

- **It starts by itself** whenever you log in to Windows, as a task named **Gameday Lights**
  in Task Scheduler, and restarts if it stops. It runs in the background with no window.
- **It can't work** if the PC is shut down, asleep or logged out. For an always-on PC, turn on
  automatic sign-in so it comes back after a power cut.
- **Your settings and history** live in `%LOCALAPPDATA%\gameday-lights`. The log is
  `gameday-lights.log` in the same folder.

Next: **[set it up](first-setup.md)**.

## Removing it

```powershell
& ([scriptblock]::Create((irm https://github.com/notoriousWRG/gameday-lights/releases/latest/download/bootstrap.ps1))) -Uninstall
```

This stops the app and removes the program and the task. Your settings and history are kept,
and the command tells you which folder to delete if you want them gone too (or add `-Purge`).
