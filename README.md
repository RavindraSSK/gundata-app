<div align="center">

# 🎲 Gundata
### The Sankranti Dice Game — reimagined for mobile

**A Flutter game that brings the Telugu village dice game *Gundata* to your phone —<br>play with AI bots, with family on one phone, and (soon) with friends anywhere through private rooms.**

![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.14-0175C2?logo=dart&logoColor=white)
![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20iOS%20%7C%20Web-7B1E1E)
![Tests](https://img.shields.io/badge/Tests-35%2B%20passing-2E7D32)
![Status](https://img.shields.io/badge/Status-Active%20development-F2B705)
![Money](https://img.shields.io/badge/Real%20money-None-C62828)

*Made by **SSK AI Hub** · Ravindra (Ravi) Medicharla*

</div>

---

## 📌 Why this project

Every Sankranti, villages across Andhra Pradesh and Telangana gather around **Gundata** — six dice, a betting board, and a lot of noise. Many family members can't join the outdoor game, and Telugu families abroad miss it completely.

**Gundata** turns that tradition into a polished, fair, family-friendly mobile game:

- 🏡 **Play at home** with family on one phone, or against AI bots
- 🌍 **Play across distances** — relatives in the US and in the village on the same board, with a room code
- 🪙 **Virtual coins only** — no real money, no cash-out, ever

> This is also my end-to-end product build: game design → rules engine → AI agents → UX/animation → testing → store launch.

---

## ✅ What's built so far

| Area | What's done | Highlights |
|---|---|---|
| 🧠 **Game engine** (pure Dart) | Dice, bets, payouts, table logic | Rule packs are pluggable · payout tables are config, not hard-coded |
| 🎯 **Classic Gundata** | Bet on 1–6 · 2 matches = 2×, 3 = 3× … 6 = 6× | Exact payout math verified (house edge ≈ 13.9%) |
| ⚖️ **Pedda / Chinna Bazar** | Sum of 6 dice · Chinna 6–20, Pedda 22–36, 21 = house | Second traditional mode on the same engine |
| 🏦 **Banker modes** | House banker **or** rotating banker (village style) | Banker-bust handling: winners share what's left |
| 🤖 **AI bots** | 4 personalities | Cautious · Bold · Steady · Superstitious (chases "hot" numbers 😄) |
| 🎨 **Modern UI** | Festive maroon & gold theme | Big colorful number tiles · green felt dice mat · casino coin chips · gold ROLL button |
| 🎬 **Result animations** | A full reveal sequence | Shaking mat → dice land one by one → winning dice lift & glow → ×3 badges → coin count-up → confetti of 🌼🪁🪙 → **JACKPOT** rays |
| 🖼️ **Board themes** | 4 themes | **Numbers** · **Cinema Stars** (original characters) · **Sankranti Village** (Kodi, Gangireddu, Gaali Patam…) · **My Photos** |
| 📷 **My Photos** | Each player picks 6 photos from their gallery | Become dice faces & board tiles · stored only on device |
| ✅ **Fair-play trust** | "Fair rolls" history strip | Secure RNG · last 50 rolls kept for transparency |
| 👨‍👩‍👧 **Family Mode** | 2–8 players on one phone | Turn-by-turn betting · rotating 👑 banker · winner burst |
| 🌐 **Online rooms** | Create / Join with a 6-letter code | Live sync on Firebase · WhatsApp invite · synced dice reveal on every phone · secure rules |
| 🧪 **Testing** | Unit + widget tests | Engine, bots (300-round simulations), UI flows |

---

## 🎮 How to play

1. Pick a mode — **Classic** or **Pedda / Chinna**
2. Pick a board theme
3. Choose a coin chip (10 · 25 · 50 · 100) and tap tiles to bet
4. Hit **ROLL 🎲** and watch the reveal

**Classic payouts**

| Dice matching your pick | Result |
|---|---|
| 0 or 1 | Lose bet |
| 2 | Win 2× + bet back |
| 3 | Win 3× + bet back |
| 4 / 5 | Win 4× / 5× + bet back |
| 6 | **JACKPOT** — 6× + bet back 🎉 |

---

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph UI["Flutter UI"]
        H[Home screen<br/>modes · themes] --> T[Table screen<br/>board · dice · effects]
        H --> P[My Photos editor]
    end
    subgraph Engine["Game engine (pure Dart, no UI)"]
        GT[GameTable<br/>bets · settle · banker]
        RP[RulePacks<br/>Classic · Bazar]
        DR[DiceRoller<br/>Secure · Fixed]
        BOT[Bot strategies<br/>4 personalities]
    end
    T --> GT
    GT --> RP
    GT --> DR
    T --> BOT --> GT
    P --> S[(On-device storage)]
```

**Design choices**
- **Engine has zero UI code** → fully unit-testable, and the same engine will run on the server for online rooms
- **Rule packs** → new game modes plug in without touching table logic
- **Dice roller interface** → secure random offline today, server-authoritative rolls online tomorrow (anti-cheat)

---

## 🧰 Tech stack

| Layer | Tech |
|---|---|
| App | Flutter 3.50 · Dart 3.14 · Material 3 |
| Animations | Implicit animations, custom painters, particle confetti |
| Storage | `shared_preferences` (on-device) |
| Media | `image_picker` |
| Online | Firebase Anonymous Auth · Cloud Firestore (live rooms) · security rules |
| Ads *(planned)* | AdMob rewarded ads |

---

## 📁 Project structure

```
lib/
├── engine/                 # Pure Dart game logic
│   ├── bet.dart            # Bet, BetResult, BetException
│   ├── dice.dart           # Secure & fixed dice rollers
│   ├── rules.dart          # Classic + Pedda/Chinna rule packs
│   ├── game_table.dart     # Players, betting, settling, banker modes
│   └── bots.dart           # 4 AI bot personalities
├── ui/
│   ├── home_screen.dart    # Modes, themes, play options
│   ├── table_screen.dart   # The game table + reveal sequence
│   ├── board_themes.dart   # Numbers / Cinema / Village / My Photos
│   ├── my_photos_screen.dart
│   ├── photo_store.dart
│   ├── theme.dart          # Sankranti color palette
│   └── widgets/            # Tiles, chips, dice, effects (confetti, burst)
└── main.dart
test/                       # Engine, bot and widget tests
assets/themes/              # Theme artwork
```

---

## 🚀 Run it locally

```bash
git clone <this-repo>
cd gundata
flutter pub get
flutter test              # run all tests
flutter run -d chrome     # play in the browser
```

---

## 🗺️ Roadmap

### Phase 1 — Core game ✅
- [x] Rules engine + payouts + banker modes
- [x] AI bots with personalities
- [x] Modern festive UI + result animations
- [x] Board themes + My Photos

### Phase 2 — Play together ✅
- [x] **Online rooms** — Create Room → share code on WhatsApp → friends Join
- [x] **Private family rooms** — 2–8 players, host controls, rotating banker
- [x] **Family Mode** — pass-and-play on one phone, no internet needed
- [x] Firestore security rules (players can only touch their own bets)
- [ ] Server-authoritative dice rolls via Cloud Functions (anti-cheat for public tables)

### Phase 3 — Feel & polish
- [ ] Realistic 3D dice physics
- [ ] Sound effects + Telugu voice callouts ("Rendu!", "Moodu!")
- [ ] Telugu + English language
- [ ] Original character artwork for Cinema & Village themes

### Phase 4 — Product
- [ ] Coins saved to account, daily bonus, levels
- [ ] Friends & family leaderboards, achievements
- [ ] Festival events (Bhogi · Sankranti · Kanuma, Ugadi, Dasara, Diwali)
- [ ] Rewarded ads + cosmetic skins (no pay-to-win)

### Phase 5 — Launch
- [ ] Google Play closed test → public launch
- [ ] iOS App Store
- [ ] Sankranti 2028 festival campaign

---

## 🛡️ Responsible play

- **Virtual coins only.** No real money, no cash-out, no coin transfers between players.
- Built as a **social / family game**, in line with India's Promotion and Regulation of Online Gaming Act, 2025.
- **No real celebrities' names or images** — all characters are original. "My Photos" stays on the player's own device.

---

## 👤 Author

**Ravindra (Ravi) Medicharla** — M.S. Artificial Intelligence, Saint Louis University
**SSK AI Hub** · [ravindrassk.com](https://ravindrassk.com) · [GitHub](https://github.com/RavindraSSK) · [LinkedIn](https://www.linkedin.com/in/ravindra-ssk-medicharla-45ba44123/)

<div align="center">

*🪁 Made with love for Sankranti — Made by SSK AI Hub 🪁*

© 2026 SSK AI Hub. All rights reserved.

</div>
