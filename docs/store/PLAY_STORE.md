# Google Play Listing - Silver Suite (v1.1.0)

Source: portfolio/upgrade-2026-11-06/silversuite/listing-proposal.md section D, adjusted to the 1.1.0 build.
No price in any text. Not claimed because not built: launcher, SOS location sharing, set-up-for-someone flow.

## Identity

| Field | Value |
|---|---|
| Title (30) | `Silver Suite: Senior Phone Kit` |
| Short description (78) | `Big buttons for seniors: pill reminders, one-tap family calls, SOS, flashlight` |
| Package | `com.idealai.silversuite` |
| Category | Tools |
| Contact | `nalhamzy@gmail.com` |
| Website | `https://nalhamzy.github.io/silver-suite/` |
| Privacy policy | `https://nalhamzy.github.io/silver-suite/privacy.html` |
| Content rating | Everyone |

## Full description

```
Silver Suite is a simple phone kit for seniors and the elderly: big buttons, large text, medication reminders, one-tap calls to family and an SOS button, all on one calm screen.

Setting up a phone for an elderly parent? Add their medications, their family contacts and their emergency contact in a few minutes, then hand it over. Everything stays on the phone, with no account to create.

PILL REMINDER AND MEDICATION LOG
• Add each pill or medicine with dose, colour and times
• A reminder notification rings at each time, even when the app is closed
• Tap "Taken" to log the dose; see what's next today

ONE-TAP CALLS
• Big contact cards for family, doctors, carers and neighbours
• Mark emergency contacts so they appear on the SOS screen

SOS EMERGENCY BUTTON
• Calls your local emergency number after a confirm step
• Text your emergency contacts with one tap

FLASHLIGHT, MAGNIFIER, NOTES, CALCULATOR
• Flashlight with a bright-screen fallback
• Camera magnifier: point at a label or menu, zoom in, turn on the light and freeze the picture
• Large-text notes
• Big-key calculator

BUILT FOR OLDER EYES AND HANDS
• Large text with three size settings and dark mode
• Big tap targets on every screen

PRIVATE
No account, no cloud sync, no ads. Contacts, medications, notes and settings stay on the device.

SILVER+
Try everything for 7 days. After the trial the free version keeps 3 medications, 3 contacts and 5 notes. Silver+ is a one-time purchase for unlimited medications, contacts and notes. No subscription.

Silver Suite is not a medical device. In an emergency, call your local emergency number.
```

## Release notes (en-US)

```
• Pill reminders now ring at the times you set (allow notifications when asked).
• SOS calls your local emergency number and can text your emergency contacts.
• The magnifier now uses the camera: zoom, light and freeze.
• No more ads.
• Small fixes.
```

## Console changes the operator must make (CHANGE)

| Where | Change |
|---|---|
| App content > Ads | "Contains ads" -> **No** |
| App content > Data safety | Remove "Advertising ID" collected/shared. Answer: no data collected, no data shared (purchases are handled by Google Play) |
| App content > Advertising ID | Answer **No** (the manifest strips AD_ID) |
| Content rating questionnaire | Ads: No |
| Store listing | Paste the text above; do not call it a launcher |

## In-app products

| Product ID | Type | Description |
|---|---|---|
| `ss_premium_lifetime` | Managed product | Silver+ Lifetime (price set in Play Console only) |
