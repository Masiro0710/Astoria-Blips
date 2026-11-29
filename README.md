# Astoria-Blips v2.0.0

A lightweight shop status blip and in-world shop management system for FiveM.

## Features

- QBCore, Qbox compatibility mode, and ESX Legacy bridge.
- Automatic framework and notification detection.
- Configurable open and preparing blips for each job.
- `/shopmenu` opens a unified NUI management panel.
- Shop status is controlled by a visual toggle.
- Birdy account ID and opening/closing post text are editable in the NUI.
- Opening and closing post text supports line breaks.
- `/setshopmenu` places one persistent interaction point at the command user's current position.
- Players with a registered, on-duty shop job can press E within `Config.ShopMenu.Radius` to open the same NUI.
- Manual closing is not blocked by other employees being on duty.
- Optional automatic closing when the last on-duty employee leaves or goes off duty.
- Birdy failures do not prevent shop state changes.
- Legacy `/openshop`, `/closeshop`, `/shopbirdy`, `/openmessage`, and `/closemessage` commands are replaced by the NUI workflow except `/openshop` and `/closeshop`, which remain available.

## Requirements

- FiveM server
- oxmysql
- One supported framework: qb-core, qbx_core with qb-core compatibility export, or es_extended
- lb-phone for Birdy posting (optional)

## Installation

1. Place the `Astoria-Blips` folder in your resources directory.
2. Import `sql/install.sql` into your database. The resource also creates the tables automatically.
3. Configure `config.lua`.
4. Add `ensure Astoria-Blips` after your framework and oxmysql in `server.cfg`.
5. Grant the permission for `/setshopmenu` to the desired staff group.

Example ACE permission:

```cfg
add_ace group.admin astoria.shopmenu.set allow
```

For QBCore, `Config.ShopMenu.AllowQBCoreAdmin = true` also permits admin/god users.

## Configuration

### Framework and notifications

```lua
Config.Framework = 'auto_detect'
Config.Notify = 'auto_detect'
Config.Locale = 'ja'
```

### Shop menu interaction

```lua
Config.ShopMenu = {
    Radius = 2.0,
    DrawMarker = true,
    MarkerDistance = 15.0,
    MarkerType = 2,
    MarkerScale = vector3(0.22, 0.22, 0.22),
    MarkerColor = { r = 80, g = 190, b = 140, a = 180 },
    Control = 38,
    SetCommandAce = 'astoria.shopmenu.set',
    AllowQBCoreAdmin = true,
    AllowConsole = true
}
```

`/setshopmenu` stores one shared location in the database. Running the command again replaces the previous location.

### Shop blips

Add or edit entries in `Config.Shops`. The key must match the framework job name.

```lua
Config.Shops = {
    ['uwu'] = {
        label = 'Cat Cafe',
        openBlip = {
            sprite = 954,
            color = 61,
            scale = 1.0,
            coords = vector3(-581.05, -1070.06, 22.33)
        },
        closedBlip = {
            sprite = 954,
            color = 72,
            scale = 1.0,
            coords = vector3(-581.05, -1070.06, 22.33)
        }
    }
}
```

### Automatic closing

```lua
Config.AutoClose = {
    Enabled = true,
    CheckInterval = 5000
}
```

Only an open shop is automatically closed when its on-duty employee count reaches zero. A manual close always succeeds for an authorized on-duty employee, regardless of how many other employees remain on duty. A closed shop will not reopen automatically when an employee is still on duty.

## Commands

| Command | Description |
| --- | --- |
| `/shopmenu` | Open the shop management NUI |
| `/setshopmenu` | Set or replace the shared E-key interaction location (admin/ACE) |
| `/openshop` | Set the current job's shop to open |
| `/closeshop` | Set the current job's shop to preparing |

The NUI includes Birdy account configuration and multiline opening/closing post editors. The previous text commands `/shopbirdy`, `/openmessage`, and `/closemessage` are no longer needed.

## Duty recognition

For QBCore/Qbox compatibility mode, the resource reads the current server-side `PlayerData.job.name` and `PlayerData.job.onduty` from the framework player object. It does not maintain a separate duty database and does not modify ps-multijob. Duty changes are re-evaluated through QBCore's job update event and a periodic authoritative player-data check.

ESX Legacy has no universal standard duty flag, so registered ESX jobs are treated as on duty.

## Birdy integration

When `Config.Birdy.Enabled` is true and the configured lb-phone resource is running, the resource calls the configured export (default `PostBirdy`) with the saved Birdy account ID and the selected post body. Newlines are retained in the text sent to the export. A Birdy posting failure is logged and does not roll back the shop state.

## Blip sprite note

The resource passes the configured sprite ID to the native `SetBlipSprite`. Some high-numbered/DLC sprite IDs depend on the game build and compatible minimap/GFX/YTD assets. A resource rewrite cannot independently add missing GTA map sprite definitions or textures. If high-numbered sprites still render incorrectly, the client-side minimap assets must be investigated separately.

## Version 2 redesign

Version 2 is a clean redesign and is not a drop-in configuration/database migration from v1.0.x. The shop job names and blip definitions can be carried over, while Birdy settings should be entered/saved once through the new UI. Existing rows in the v1 `astoria_shop_birdy` table are copied into `astoria_shop_settings` automatically with `INSERT IGNORE`; the original table is not modified or deleted.
