# Throw Simulator (working title)

A Roblox throw-and-collect simulator. Hold to swing the power meter, let go in the
yellow PERFECT zone for a bonus, earn coins by distance, buy strength and better
throwables. Progress saves between sessions. Works on PC and phones (big THROW button).

The code lives here in GitHub and syncs into Roblox Studio with [Rojo](https://rojo.space).
Art, maps and anything you build by hand stays in Studio.

## One-time setup (about 15 minutes)

1. **Install the basics**
   - [Visual Studio Code](https://code.visualstudio.com/) (a text editor for the code).
   - [GitHub Desktop](https://desktop.github.com/) (the easiest way to download and upload this repo).
2. **Download this repo**: in GitHub Desktop choose *File > Clone repository*, pick this repo, and note the folder it saves to.
3. **Install Rokit** (it installs Rojo for you):
   - Windows: open PowerShell and run
     `Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression`
   - Mac: open Terminal and run
     `curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash`
   - Close and reopen the terminal afterwards.
4. **Install Rojo and its Studio plugin**: in a terminal, go into the repo folder (`cd` followed by the folder path) and run:
   ```
   rokit install
   rojo plugin install
   ```
   (You can also get the plugin from the [Creator Store](https://create.roblox.com/store/asset/13916111004/Rojo).)
5. **Optional VS Code extensions**: "Rojo - Roblox Studio Sync" and "Luau Language Server".

## Every time you work on the game

1. In a terminal in the repo folder, run `rojo serve` and leave it running.
2. Open Roblox Studio. The first time, start a new **Baseplate** place and save it
   (File > Save to Roblox) so it becomes your game.
3. In Studio go to the **Plugins** tab, click **Rojo**, then **Connect**.
   The scripts from `src/` appear in Studio and update whenever the files change.
4. Press **Play** to test. Hold the left mouse button, let go to throw.

To make saving work while testing in Studio: *Game Settings > Security >
Enable Studio Access to API Services*. In newer Studio this is
*File > Experience Settings > Security*, and the place must be published first
(*File > Publish to Roblox*).

## Where things are

| Folder | Shows up in Studio as | What it does |
|---|---|---|
| `src/shared/Config.luau` | ReplicatedStorage > Shared > Config | All prices, speeds and rewards. Balance the game here. |
| `src/server/Main.server.luau` | ServerScriptService > Server > Main | Throwing, coins, shop, game passes (server decides everything). |
| `src/server/PlayerData.luau` | ServerScriptService > Server > PlayerData | Loading and saving progress. |
| `src/server/World.luau` | ServerScriptService > Server > World | Builds a placeholder throwing field until you build a real map. |
| `src/client/Main.client.luau` | StarterPlayerScripts > Client > Main | Screen layout, shop, power meter, throw controls. |
| `src/client/Ui.luau` | StarterPlayerScripts > Client > Ui | Cartoon button and animation helpers. |
| `src/client/Effects.luau` | StarterPlayerScripts > Client > Effects | Sounds, screen shake, particles, chase camera. |
| `src/client/PetUi.luau` | StarterPlayerScripts > Client > PetUi | Egg shop, hatching animation, pet inventory. |
| `src/client/PetFollow.client.luau` | StarterPlayerScripts > Client > PetFollow | Draws everyone's pets following them. |
| `src/shared/Pets.luau` | ReplicatedStorage > Shared > Pets | Every egg and pet (odds, coin boosts, looks). |
| `src/server/EggStands.luau` | ServerScriptService > Server > EggStands | The egg stands at the back of the launch pen. |

## Turning on the game passes

1. Publish the game, then in the [Creator Hub](https://create.roblox.com/dashboard/creations)
   open it and go to *Monetization > Passes* and create a pass.
2. Copy its ID into `src/shared/Config.luau` under `Config.GamePasses`:
   - `DoubleCoins`: doubles all coins earned.
   - `AutoThrow`: throws automatically, one after another; players switch it on and off with the AUTO button.
   - `ExtraPetSlots`: lets players have 2 more pets out at once (5 instead of 3).
   Each button appears in game as soon as its ID is filled in.

## Turning on coin packs (developer products)

1. In the Creator Hub, open the game and go to *Monetization > Developer Products*, then create one product per pack.
2. Paste each ID into `Config.CoinPacks` in `src/shared/Config.luau`.
   A green "+" appears next to the coin counter once any ID is filled in.
   Each pack gives coins worth a few strength upgrades at the player's current level, so it stays useful all game.

## Music, sounds and codes

- **Music:** in Studio open the Toolbox, choose *Audio*, then *Music*. Right-click a track you like
  and copy its asset ID, then paste it into `Config.Music.Main` as `"rbxassetid://<id>"`.
  The MUSIC button appears once a track is set.
- **Sounds:** swap any of `Config.Sounds` for a Toolbox sound the same way.
- **Codes:** edit `Config.Codes`. Set `Enabled = true` on `1KLIKES` when the game hits 1,000 likes.
- **Before launch:** set `Config.StudioTestCoins = 0`.

## Building your own map

Build anything you like in Studio and put it in a Model named `ThrowField` in Workspace.
The placeholder field is then skipped. Keep a SpawnLocation facing the direction players should throw.
