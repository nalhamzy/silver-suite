# App Store Listing - Silver Suite (v1.1.0)

Source: portfolio/upgrade-2026-11-06/silversuite/listing-proposal.md, trimmed to what the 1.1.0 build does.
Every claim below is implemented in this build. No price appears in any text (Apple 2.3.7).
Not in the build, so not claimed: set-up-for-someone first run, SOS location sharing, caregiver check-in, localisation beyond English.

## Identity

| Field | Value |
|---|---|
| Name (30) | `Silver Suite: Senior Phone Kit` |
| Subtitle (27) | `Elderly Pill Reminder & SOS` |
| Bundle ID | `com.idealai.silversuite` |
| Primary language | English (U.S.) |
| Category | Utilities (secondary Lifestyle) |
| Age rating | 4+ |

## Keywords (99)

```
big,button,large,text,easy,simple,emergency,medication,magnifier,flashlight,parents,caregiver,alarm
```

## Promotional text (164)

```
Set up Mom or Dad's phone: big buttons, pill reminders that ring on time, one-tap family calls, an SOS screen and a flashlight. No account. Data stays on the phone.
```

## Description

```
Make Mom or Dad's phone easy again: big buttons, pill reminders that ring on time, and help one tap away.

Silver Suite turns a crowded smartphone into one calm screen with large text, a big clock and the few tools older adults use every day. Set it up for a parent in a few minutes, or use it yourself.

PILL REMINDERS
• Add each medication with its dose, colour and times of day
• A reminder rings at every time you set, even when the app is closed
• Tap "Taken" to log it; today's list shows what is done and what is next

CALL FAMILY WITH ONE TAP
• Big contact cards for family, doctors and neighbours
• Mark anyone as an emergency contact

SOS
• One big button calls your local emergency number, after a confirm step so it never dials by accident
• Text your emergency contacts with one tap
• Your emergency contacts are listed right under the SOS button

EVERYDAY TOOLS
• Flashlight: uses the camera light, with a bright-screen fallback
• Magnifier: point the camera at a label or menu, zoom in, turn on the light and freeze the picture
• Large-text notes for lists, numbers and appointments
• A simple calculator with big keys

EASY TO SEE, EASY TO TAP
• Three text sizes and dark mode
• Large tap targets throughout

PRIVATE BY DESIGN
No account and no cloud. Your contacts, medications, notes and settings stay on this phone. No ads and no tracking.

SILVER+
Try everything for 7 days. After that, the free version keeps up to 3 medications, 3 contacts and 5 notes. Silver+ is one lifetime purchase that unlocks unlimited medications, contacts and notes. No subscription. Restore it any time on the same Apple ID.

Silver Suite is not a medical device and does not replace advice from your doctor or pharmacist. In an emergency, always call your local emergency number.

Privacy: https://nalhamzy.github.io/silver-suite/privacy.html
```

## What's New (1.1.0)

```
• Pill reminders now ring at the times you set (allow notifications when asked).
• SOS calls your local emergency number and can text your emergency contacts.
• The magnifier now uses the camera: zoom, light and freeze.
• No more ads. Silver+ unlocks unlimited medications, contacts and notes.
• Small fixes.
```

## Other locales

en-GB / en-AU and es-MX drafts are in the proposal (section C); have es-MX checked by a native speaker, and reword any line that names a feature not in this list. Do not publish de-DE, pt-BR or ar-SA until the app UI is translated. Audit each short field with ops/ci-cd/tools/store_price_audit.py.

## URLs

| Field | URL |
|---|---|
| Support | `https://nalhamzy.github.io/silver-suite/#support` |
| Marketing | `https://nalhamzy.github.io/silver-suite/` |
| Privacy policy | `https://nalhamzy.github.io/silver-suite/privacy.html` |

## Review notes

```
No login. On first launch a 7-day local trial is active, so all features are unlocked. To see the paywall, tap More > Silver+. The only product is the non-consumable ss_premium_lifetime; Restore purchases is on the same screen. Pills: tap Add, enter a name and a time a minute ahead, keep "Remind me" on, and a notification fires at that time. SOS: tap the big button; a confirm dialog appears before the dialer opens, so no call is placed unless "Call" is confirmed. Magnifier: uses the camera (permission asked on first open). The flashlight uses the camera light only to toggle the torch.
```

## App Privacy answers (CHANGE in App Store Connect)

1.1.0 has no ads SDK and no analytics by default. Set **Data Not Collected**.

| Category | Answer |
|---|---|
| Identifiers (Device ID / advertising ID) | REMOVE (was "Yes, AdMob") |
| Usage Data (product interaction, advertising data) | REMOVE (was "Yes, AdMob") |
| Everything else | Not collected |
| Tracking | No |

Optional anonymous usage counts (EventLogger) are off unless the release build sets EVENTS_URL. If the operator turns them on, declare Usage Data > Product Interaction, not linked to identity, not used for tracking.

## In-App Purchases

| Product | Type | Reference |
|---|---|---|
| Silver+ Lifetime | Non-Consumable | `ss_premium_lifetime` (price is set in ASC only) |

## Screenshot captions

1. The senior phone kit for Mom & Dad
2. Pill reminders that ring on time
3. Call family with one big tap
4. SOS: call for help, text your family
5. Read labels with your camera
6. Flashlight, notes and a big calculator
7. Big text, dark mode, calm screens
8. Private: no account, no cloud
