# Keeping it up to date

!!! note "While this is an early version"
    The lines below name the version (`v0.1.0rc2`). When a newer version is out, the person who
    set this up will send you its line, or the lines on this page will change.

Updating is manual: nothing changes on your computer until you run the installer again. A new
version is never installed for you.

## Windows

Open PowerShell and run the same install line again:

```powershell
& ([scriptblock]::Create((irm https://github.com/notoriousWRG/gameday-lights/releases/download/v0.1.0rc2/bootstrap.ps1))) -Version v0.1.0rc2
```

It does the same as on a Mac, and it also won't update during a game. To update anyway, or to
pick a version, run it with options:

```powershell
& ([scriptblock]::Create((irm https://github.com/notoriousWRG/gameday-lights/releases/download/v0.1.0rc2/bootstrap.ps1))) -Version v0.1.0rc2 -Force
```

## Mac

Run the same install line again:

```bash
curl -fsSL https://github.com/notoriousWRG/gameday-lights/releases/download/v0.1.0rc2/bootstrap.sh | sh -s -- --version v0.1.0rc2
```

It installs the newest release over the old one, keeps your settings and history, and
restarts the app. Open the **Diagnostics** tab afterward to see the new version number.

The release notes for every version are on the
[releases page](https://github.com/notoriousWRG/gameday-lights/releases); they say what changed and
whether you need to do anything.

!!! note "It won't update during a game"
    The app restarts when it updates, and a score that happens during the restart wouldn't
    light. So if a game is being watched, the installer stops and tells you to run it again
    afterward. Add `--force` only if you don't mind missing a score:

    ```bash
    curl -fsSL https://github.com/notoriousWRG/gameday-lights/releases/download/v0.1.0rc2/bootstrap.sh | sh -s -- --version v0.1.0rc2 --force
    ```

## Going back to an older version

Name the version you want:

```bash
curl -fsSL https://github.com/notoriousWRG/gameday-lights/releases/download/v0.1.0/bootstrap.sh | sh -s -- --version v0.1.0
```
