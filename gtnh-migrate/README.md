# gtnh-migrate

Copies your personal GTNH client data from an old Prism Launcher instance to a new one (Windows):

- JourneyMap map tiles and waypoints (handles JourneyMap renaming the server folder, e.g. `server~_~_<id>` → `server_<id>`)
- VisualProspecting ore veins
- NEI bookmarks (`saves/NEI`)
- `options.txt`, `servers.dat`, screenshots

It does not touch `mods/`, `config/` or `scripts/`. Anything it replaces is backed up to `migrate-backup-<timestamp>` inside the new instance's `.minecraft`.

## Usage

Close the game first. In PowerShell, from the folder with the script:

```powershell
powershell -ExecutionPolicy Bypass -File .\gtnh_migrate.ps1 -Old "$env:APPDATA\PrismLauncher\instances\<old instance>" -New "$env:APPDATA\PrismLauncher\instances\<new instance>" -DryRun
```

Check the list, then run the same command without `-DryRun` to actually copy.

Instance folder names are in Prism (right-click the instance → Folder).
