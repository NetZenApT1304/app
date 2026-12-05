# 💎 Sapphire Nights (Roblox)

A Vegas-style card and table game played entirely on screen with free in-game chips. There's no map and no walking around: players get a **loading screen**, then a **main menu**, and every game opens in its own window. Closing a window takes you back to the menu.

- **Loading screen**: a spinning sapphire, the gold Sapphire Nights logo, twinkling stars and a progress bar with casino tips. It replaces Roblox's default loading screen and fades into the menu once your chips have loaded.
- **Main menu**: an animated backdrop of drifting card suits, your chip counter, a profile card with your headshot and equipped title, six game tiles and a bottom bar (🎁 Free Chips, 🛍 Boutique, 🏆 Leaderboards, 🔊 Sound).

The games:

- **Slots**: "Sapphire 7s", 3 reels. Three 💎 pays 300x.
- **Blackjack**: 6-deck shoe, 3:2 blackjack, double down.
- **Roulette**: single zero, with a clickable betting layout.
- **Texas Hold'em** (new): you against three house players (Lucky Lou, Diamond Dana and Old Sal), each with their own style. It's fixed-limit with antes, and you watch every bot's move play out at the table.
- **Plinko** (new): drop balls through 12 rows of pegs into 13 slots. Pick Low, Medium or High risk; High pays up to 170x on the edges. Several balls can be in the air at once.
- **Higher or Lower** (new): guess whether the next card is higher or lower (ties count as right). Each right guess grows your pot by the odds shown on the button. Cash out any time, or skip a card you don't like.
- **Mines** (new): a 5x5 minesweeper-style grid. Pick 1–24 mines and flip tiles: each 💎 raises your multiplier, a 💣 loses the bet. Cash out whenever you like.
- **Electric Derby**: one shared horse race for the whole server, on a loop. The menu tile counts down to the next race.
- **👥 Player vs player**: picking Blackjack or Hold'em asks **vs the House** or **vs Players**.
  - **Hold'em vs Players**: real-player tables for 2–4 people, with a turn timer.
  - **Blackjack Duel**: two players each put in the stake, no dealer, and closest to 21 takes the pot. Rematches start automatically.
  - Find opponents with **⚡ Quick Match** (seats you with anyone waiting at your stake) or **✉ Invite a Friend** (pick someone in the server; they get an Accept / Decline popup). You can also invite more people from inside a table.
- **VIP Lounge**: for VIP Lounge Pass holders. Diamond slots (max bet 10,000), high limit blackjack (max bet 50,000), high stakes Hold'em (1,000 and 2,500 tables) and a VIP bar that gives 50 free chips a day.

New players start with **50 chips**, and 🎁 Free Chips gives **10 free chips a day**, plus a small refill if you go broke.

The **Sapphire Boutique** sells cosmetics for chips, all shown on screen:

- **Titles**: shown on your profile card, the leaderboards and at the poker table
- **Card backs**: the face-down cards in blackjack and poker
- **Table felts**: the cloth on your blackjack and poker tables
- **VIP Lounge Pass** (10,000 chips, one-time)
- **💠 Exclusive** card backs and felts, bought with **Robux** as Game Passes (purely cosmetic)

There are also **global leaderboards** for Most Chips and Biggest Win, saved across every server. Every game has **sound effects**, and there's optional lounge music.

## Run it in Roblox Studio

### Quickest: open the ready-made place file

Download `SapphireNights.rbxlx` from this folder and double-click it (or File → Open in Studio), then press **Play**.
If you change any code under `src/`, rebuild it with `python3 tools/build_place.py`.

### Option A: Rojo (recommended)

1. Install [Rojo](https://rojo.space/docs/v7/getting-started/installation/) (7.4 or newer) and the Rojo Studio plugin.
2. In this folder, run:

   ```bash
   rojo serve
   ```

3. In Studio, open a new place, open the Rojo plugin and press **Connect**.
4. Press **Play**.

Or build a place file and open it directly:

```bash
rojo build -o SapphireNights.rbxlx
```

### Option B: Copy and paste (no tools)

In a new place, create these objects in the Explorer and paste in each file's contents. The object name must be the file name without the extension.

| File | Create in Studio as |
| --- | --- |
| `src/first/Loading.client.luau` | a **LocalScript** named `Loading` in `ReplicatedFirst` |
| `src/shared/*.luau` | **ModuleScripts** inside a **Folder** named `Shared` in `ReplicatedStorage` |
| `src/server/Main.server.luau` | a **Script** named `Main` inside a **Folder** named `Server` in `ServerScriptService` |
| other `src/server/*.luau` | **ModuleScripts** in that same `Server` folder |
| `src/client/Main.client.luau` | a **LocalScript** named `Main` inside a **Folder** named `Client` in `StarterPlayer > StarterPlayerScripts` |
| other `src/client/*.luau` | **ModuleScripts** in that same `Client` folder |

Players don't get an avatar (the server turns off `CharacterAutoLoads`), so whatever is in Workspace doesn't matter.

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
- **CardBack:** `Colors` (use the `seq(...)` helper for a gradient), `Accent` (border and icon colour) and `Icon`
- **Felt:** `Color` (the cloth) and `Rail` (the edge)

Don't change or reuse an existing `Id`, because that's what players' saves remember.

The server copies what each player has equipped into player attributes (`TitleId`, `CardBack`, `Felt`), and the client draws from those.

The VIP pass price is on its `vip_lounge` entry. The lounge perks (bar bonus, VIP bet limits) are in `Config.VIP`, and the high stakes poker tables are `Config.Poker.VIPStakes`. The server checks the pass on every VIP bet, so a hacked client can't open the lounge games.

## Poker

Settings are in `Config.Poker`:

- `Stakes`: the regular tables. Everyone antes the stake. Bets are 1x the stake pre-flop and on the flop, and 2x on the turn and river.
- `BankrollMultiple`: you need this many times the stake to sit down (25x covers the most a hand can cost).
- `RaiseCap`: the most raises allowed per betting round.
- `Bots`: names, avatars and personalities. `Aggression` makes a bot bet and raise more, `Looseness` makes it call more, and `Bluff` is how often it bets with nothing.

The bots estimate their chances by dealing out a few hundred random finishes of the hand, then weigh that against the pot odds. They have bottomless stacks; only your chips move. If you fold, the hand ends right away.

## Robux exclusives

The **💠 EXCLUSIVE** shop tab sells Robux-only card backs and felts as Game Passes. They start as "Coming soon" until you hook them up:

1. Publish the game, then in **Creator Hub** open the experience and go to **Monetization > Passes**.
2. Create a pass for each exclusive item: upload an icon, name it to match, and set a Robux price.
3. Copy each pass's ID into that item's `GamePassId` in `Config.Shop.Items` (the `x_back_...` and `x_felt_...` entries).

The shop shows the real price from Roblox; `RobuxPrice` is only a fallback. When someone buys a pass, the server checks ownership with Roblox, adds the item to their save and equips it. Passes bought on the website are picked up the next time they join. In Studio, purchase prompts are test purchases and don't charge real Robux.

## Player vs player

Settings are in `Config.PvP`:

- `Poker.Stakes`, `Duel.Stakes`: the stakes players can pick. Hold'em needs 25x the stake to sit down, like the house game. A duel only needs the stake.
- `Poker.TurnTime`: seconds to act before you automatically check (or fold if there's a bet to you).
- `Duel.TurnTime`: seconds per round to hit or stand before you automatically stand.
- `StartDelay`, `ResultsTime`: the pause before a hand starts and how long the result stays up.
- `InviteTimeout`, `InviteCooldown`: how long an invite lasts, and how often one player can send them.

How it works:

- `PvP.luau` handles rooms: Quick Match, invites, leaving, and one loop that drives every table's timers.
- `PvPPoker.luau` and `PvPDuel.luau` hold each game's rules.
- Each player gets their own view: you never see an opponent's face-down cards until the showdown.
- Leaving mid-hand forfeits what you've already put in. In a duel, the rival takes the pot.
- `Poker.MaxPlayers` can go up to 4, which is how many seats the table screen has.

There's no house cut: chips just move between players. Friends could pass chips to each other by losing on purpose, which would put someone higher on the Most Chips leaderboard. That's harmless while chips are free and can't be bought.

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
| Plinko | ~96% (every risk level) |
| Higher or Lower | 97% per guess |
| Mines | 97% (any number of mines) |
| Electric Derby | 92% (8% house cut on the odds) |
| Texas Hold'em | No fixed edge: it depends on how well you play against the bots |

## How it fits together

```
src/
  first/    Loading      the loading screen (ReplicatedFirst)
  shared/   Config (all numbers), Util (formatting, roulette colours)
  server/   Main         starts everything, turns avatars off
            Economy      chip balances, DataStore saving, daily bonus/refill
            Leaderboards global Most Chips / Biggest Win boards
            Shop         Boutique purchases and equipping
            Slots, Blackjack, Roulette, Poker, HorseRacing,
            Plinko, HiLo, Mines   game logic
            PvP          player-vs-player rooms, Quick Match, invites
            PvPPoker, PvPDuel   rules for real-player Hold'em and Blackjack Duel
            Remotes      RemoteEvents/Functions the client uses
  client/   Main         window manager: one window at a time over the menu
            MainMenu     home screen, game tiles, profile card
            UIKit, HUD   UI helpers, chip counter, toast messages
            Cards, Cosmetics   card visuals; equipped title / card back / felt
            Sounds       sound effects, music and mute
            SlotsUI, BlackjackUI, RouletteUI, PokerUI, RacingUI,
            PlinkoUI, HiLoUI, MinesUI,
            CashierUI, LeaderboardUI, ShopUI, VIPUI
            ModeUI       vs the House / vs Players picker
            PvPLobbyUI, InviteList, InvitePopup   stake, Quick Match, invites
            PvPPokerUI, DuelUI   real-player tables
```

The server makes every decision: random results, bet checks, balances and payouts. The client only sends a bet and animates what comes back, so exploiters can't hand themselves wins or chips.

## ⚠️ Roblox rules on gambling

Roblox doesn't allow the word "casino" in an experience's name, so the game is called **Sapphire Nights** and nothing players see says "casino". The save names in `Config` (`SapphireCasino_v1` and the leaderboard stores) still say it: players never see those, and renaming them would reset everyone's chips.


Read this before you publish. Roblox does not allow gambling with Robux or anything that has real-world value.

- **Never sell chips for Robux**, or anything that leads to chips: no developer products or game passes that give chips, bonuses, bet limits, better odds or VIP access. The VIP Lounge Pass stays chips-only because it includes free daily chips and higher limits.
- The **💠 Exclusive** Robux items are fine only because they are purely cosmetic. Keep any future Robux items that way.
- Don't let chips be traded, or exchanged for items that can be bought with Robux.
- When you publish, fill in the **Maturity & Compliance questionnaire** honestly. It asks about simulated gambling, and the answer can affect your experience's age rating.

Roblox's policies change, so check the current [Community Standards](https://en.help.roblox.com/hc/en-us/articles/203313410) and experience guidelines before you go live.

## Ideas for next steps

- Splitting pairs in blackjack, and shared multiplayer blackjack seats
- A progressive jackpot pooled across all slot machines
- Spectating friends' tables
- Private table passwords
- More shop items: menu themes, chip designs, slot reel skins
