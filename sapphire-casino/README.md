# 💎 Sapphire Casino (Roblox)

A Vegas-style casino where players gamble with free in-game chips. It has three areas:

- **Slots**: 90 "Sapphire 7s" machines in neon banks. The reels spin in the UI and the result also shows on the machine's own screen.
- **Table games**: Blackjack (6-deck shoe, 3:2 blackjack, double down) and single-zero Roulette with a clickable betting layout. The wheel on the table spins.
- **Electric Derby**: one shared horse race for the whole server, running on a loop. There are 30 seconds of betting at the kiosks, then six electric horses race down a neon track with a tote board showing live odds, then payouts.

There are also **global leaderboards** for Most Chips and Biggest Win, saved across every server. They show on two glowing boards in the lobby, in a 🏆 window, and in the player list. Every game has **sound effects**, there's optional lounge music, and a 🔊 button mutes it all.

The **Sapphire Boutique** in the lobby (or the 🛍 SHOP button) sells cosmetics for chips: overhead **titles**, **trails** and **auras** (sparkles, glow, haze, blue flames, royal radiance). Prices run from 100 to 150,000 chips. Purchases are saved, and players can equip or unequip them anytime.

The Boutique also sells the **VIP Lounge Pass** (10,000 chips, one-time). It unlocks the **VIP Lounge**, a private room behind the table games. A velvet rope, a bouncer and a glowing gold door keep everyone else out. Inside are Diamond VIP slots (max bet 10,000), a black-and-gold high-limit blackjack table (max bet 50,000), a VIP bar that pours 50 free chips a day, couches, an aquarium and a chandelier.

New players start with **50 chips**, and the Cashier gives **10 free chips a day**.

There's also the **outside plaza** (red carpet, marquee sign, pylon, palm trees), a **lobby** with a spinning sapphire statue and chandeliers, and a **Cashier**. The Cashier gives a daily bonus and a small refill for players who go broke.

The whole map is built by script when the server starts, so there's nothing to model by hand.

## Run it in Roblox Studio

### Quickest: open the ready-made place file

Download `SapphireCasino.rbxlx` from this folder and double-click it (or File → Open in Studio), then press **Play**.
If you change any code under `src/`, rebuild it with `python3 tools/build_place.py`.

### Option A: Rojo (recommended)

1. Install [Rojo](https://rojo.space/docs/v7/getting-started/installation/) (7.4 or newer) and the Rojo Studio plugin.
2. In this folder, run:

   ```bash
   rojo serve
   ```

3. In Studio, open a new **Baseplate** place, open the Rojo plugin and press **Connect**.
4. Press **Play**.

Or build a place file and open it directly:

```bash
rojo build -o SapphireCasino.rbxlx
```

### Option B: Copy and paste (no tools)

In a new Baseplate place, create these objects in the Explorer and paste in each file's contents. The object name must be the file name without the extension.

| File | Create in Studio as |
| --- | --- |
| `src/shared/*.luau` | **ModuleScripts** inside a **Folder** named `Shared` in `ReplicatedStorage` |
| `src/server/Main.server.luau` | a **Script** named `Main` inside a **Folder** named `Server` in `ServerScriptService` |
| other `src/server/*.luau` | **ModuleScripts** in that same `Server` folder |
| `src/client/Main.client.luau` | a **LocalScript** named `Main` inside a **Folder** named `Client` in `StarterPlayer > StarterPlayerScripts` |
| other `src/client/*.luau` | **ModuleScripts** in that same `Client` folder |

The script deletes the default Baseplate and SpawnLocation and builds the casino in their place.

### Saving chips

Chips are saved with DataStores. To test saving in Studio, publish the place and turn on **Game Settings > Security > Enable Studio Access to API Services**. If the DataStore isn't available, the game still runs but chips reset each session.

## Sounds

Sound IDs are in `Config.Sounds` in `src/shared/Config.luau`. They default to sounds built into Roblox (`rbxasset://sounds/...`), so they work without uploading anything, but they're basic. To upgrade:

1. In Studio, open **Toolbox > Audio** (Creator Store) and find a sound you like, such as "slot machine spin", "casino win", "card flip" or "race bell".
2. Copy its asset ID and paste it in as `Id = "rbxassetid://123456789"`.
3. To add background music, put a music ID in `Config.Sounds.Music`.

An empty `Id` turns that sound off. If a sound plays silently, check the Output window: the ID may be private or wrong.

## Shop

Items are listed in `Config.Shop.Items`. To add one, copy a line, give it a new unique `Id`, and set the name, price and look:

- **Title:** `Text` and `Color`
- **Trail:** `Colors`, using the `seq(...)` helper for a gradient
- **Aura:** `Effect` (one of `Sparkles`, `Glow`, `Smoke`, `Fire` or `Royal`) and `Color`

Don't change or reuse an existing `Id`, because that's what players' saves remember.

The VIP pass price is on its `vip_lounge` entry. The lounge perks (bar bonus, VIP bet limits) are in `Config.VIP`.

**How the VIP door works:** VIP players' characters go in a `VIPPlayer` collision group that passes through the door's `VIPDoor` group. Non-VIPs bump into the door. As a backstop against exploiters, the server also moves anyone without the pass back out of the lounge.

## Leaderboards

The two boards are stored in OrderedDataStores. Scores are submitted every time a player's chips are saved (when they leave, plus every 2 minutes), and the boards refresh every minute. Players who are in the server right now show their live numbers straight away. Without DataStore access in Studio, the boards show only the current server's players.

## Tuning

Every number is in `src/shared/Config.luau`: starting chips, bonuses, bet limits, slot symbols and payouts, race timings, horse names and colours, and the house cut.

With the default settings:

| Game | Return to player |
| --- | --- |
| Slots | ~94% |
| Blackjack | ~99% with good play (3:2, dealer stands on soft 17) |
| Roulette | 97.3% (single zero) |
| Electric Derby | 92% (8% house cut on the odds) |

## How it fits together

```
src/
  shared/   Config (all numbers), Util (formatting, roulette colours)
  server/   Main         starts everything
            MapBuilder   builds the plaza, lobby, slots floor, tables and track
            Economy      chip balances, DataStore saving, daily bonus/refill
            Leaderboards global Most Chips / Biggest Win boards
            Shop         Boutique purchases, equipping, titles/trails/auras on characters
            VIPLounge    VIP door access and keeping non-VIPs out
            Slots, Blackjack, Roulette, HorseRacing   game logic
            Remotes      RemoteEvents/Functions the client uses
  client/   Main         opens a game window from a ProximityPrompt; spins the gems
            UIKit, HUD   UI helpers, chip counter, toast messages
            Sounds       sound effects, music and mute
            SlotsUI, BlackjackUI, RouletteUI, RacingUI, CashierUI, LeaderboardUI, ShopUI
```

The server makes every decision: random results, bet checks, balances and payouts. The client only sends a bet and animates what comes back, so exploiters can't hand themselves wins or chips.

## ⚠️ Roblox rules on gambling

Read this before you publish. Roblox does not allow gambling with Robux or anything that has real-world value.

- **Never sell chips for Robux**. This includes Boutique items: they must stay chips-only (no developer products or game passes that give chips or bet multipliers).
- Don't let chips be traded, or exchanged for items that can be bought with Robux.
- When you publish, fill in the **Maturity & Compliance questionnaire** honestly. It asks about simulated gambling, and the answer can affect your experience's age rating.

Roblox's policies change, so check the current [Community Standards](https://en.help.roblox.com/hc/en-us/articles/203313410) and experience guidelines before you go live.

## Ideas for next steps

- Splitting pairs in blackjack, and shared multiplayer blackjack seats
- A progressive jackpot pooled across all slot machines
- Real horse meshes and animated legs
- More shop items: pets, hats or emotes
