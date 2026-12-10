# Custos (mobile guardian)

> **Your phone is the brake.**

The phone app for **Custos**, the trust layer for AI agent payments on the QDay Aevum testnet. It turns your phone into a **guardian** for your Custos vault: a key that can **only freeze** the vault. If your AI agent starts doing something you don't like, hold the latch for 1.5 seconds and every payment stops, wherever you are.

| | |
|---|---|
| Web dashboard | **LIVE_URL** <!-- replace with the Vercel URL --> · [repo](https://github.com/Bytes-Sage/custos-web) |
| Contracts, agent, sellers | https://github.com/Bytes-Sage/custos-backend |
| Network | QDay Aevum testnet, chain `44005` |

## Why a phone key that can only freeze

The owner wallet can do everything: unfreeze, withdraw, change the rules. You don't want that on your phone. So the app makes its **own key**, which the vault registers as its `guardian`. The contract lets the guardian call `freeze()` and nothing else:

| Action | Owner wallet | Phone (guardian) | Agent |
|---|:-:|:-:|:-:|
| Freeze | ✓ | ✓ | ✗ |
| Unfreeze | ✓ | ✗ | ✗ |
| Withdraw, change rules, change guardian | ✓ | ✗ | ✗ |
| Pay a seller (inside the rules) | ✗ | ✗ | ✓ |

If the phone is lost or stolen, the worst anyone can do with it is freeze your vault. Unlink it from the web dashboard (Settings → Mobile) and link a new one.

## Linking (one QR scan)

1. In the web dashboard, open **Settings → Mobile**. It shows a QR code with a `custos://link?…` link (chain, vault, factory, RPC, agent API).
2. In the app, scan it (or paste the link). The app runs **4 checks against the chain**, including that the vault was really created by the known Custos factory for that network. The factory in the QR is never trusted on its own.
3. The app creates a guardian key in the phone's secure storage and shows its address. The key never leaves the phone.
4. Paste that address in the dashboard and press **Link phone** (`setGuardian`, signed by your owner wallet). Send the phone a little tQDAY for gas: one button.
5. The app notices it's linked and opens the Vault.

## Screens

| Screen | What it does |
|---|---|
| Splash, onboarding | The latch story in four pages |
| Setup | Scan or paste the link, chain checks, guardian key, waits until it's linked |
| **Vault** | Live latch and balance, today's budget, **hold to freeze** (1.5 s, ticks while holding, a "clunk" when it locks, springs back if you let go), phone gas and "freezes left" |
| Activity | Paid, refunded and blocked payments read from the chain, with escrow timelines and explorer links. Agent-only data is labelled "Reported by agent" |
| Sellers | Seller scores, cut-off, recent outcomes |
| Rules | The live rules, with the mandate hash checked by the phone itself |
| Settings | Theme (Obsidian, Ivory, Lattice), alerts, guardian address, unlink |

Alerts (as in-app toasts) for refunds, blocked payments, sellers being cut off, and freezes from the dashboard.

## How it reads the chain

- Everything comes from the Aevum RPC, polled every 5 s: vault state, escrow and reputation events (fetched in 1,000-block chunks from the deploy block), and `MandateSet`.
- The phone recomputes `mandateHashFor(params, sellers)` and compares it with the hash stored in the vault.
- Seller names and agent-only "blocked" events come from the agent API, and are labelled as such.
- A freeze is a normal transaction from the guardian key, so the phone needs a little tQDAY for gas.

## Run it

Needs Flutter (Dart SDK 3.14+) and an Android device or emulator.

```bash
flutter pub get
flutter run
```

To test against a local copy of Aevum, start it from the web repo with `./scripts/dev-fork.sh --redeploy --story --lan`. The emulator reaches your computer at `10.0.2.2`, and a real phone on the same Wi-Fi uses your computer's LAN address.

Known networks and their factory addresses are in [`lib/config.dart`](lib/config.dart).

```bash
flutter analyze
flutter test
```

## Stack

Flutter · Riverpod · web3dart · flutter_secure_storage (guardian key) · mobile_scanner (QR) · url_launcher (explorer links).

| Folder | What |
|---|---|
| `lib/screens/` | Splash, onboarding, setup, vault, activity, sellers, rules, settings |
| `lib/widgets/` | The latch, gauges, haptics, toasts |
| `lib/data/` | Chain indexer, agent API client, polling state |
| `lib/theme/` | Tokens for the 3 themes, motion, shared widgets |
| `lib/chain.dart`, `guardian_key.dart`, `link_uri.dart` | Vault reads, the freeze transaction, the guardian key, the link format |

## Known limits

- Android only for now.
- Alerts appear while the app is open. Background push notifications aren't built yet.
