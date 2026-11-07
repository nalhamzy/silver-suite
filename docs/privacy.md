---
title: Privacy Policy
permalink: /privacy.html
---

# Silver Suite — Privacy Policy

_Effective date: 7 November 2026 (version 1.1.0)_

Silver Suite ("the app") is built by Nasir Alhamzy. This document is the full story of what the app does with your information.

## TL;DR

- **No account. No login.** The app works fully the moment you open it.
- **All your data stays on your phone.** Contacts, pills, notes, settings — local only.
- **No ads. No tracking.** Version 1.1.0 contains no advertising code.
- **No third-party analytics.** No Google Analytics, no Sentry, no Mixpanel, no Meta SDK.
- **No data sales. Ever.**

## Data we collect

**Silver Suite itself collects nothing.** There is no crash reporter and no account system. The only thing a build can send is the optional anonymous usage counts described below. 

### Ads and tracking

Version 1.1.0 has no ads and contains no advertising or tracking code. It does not read your advertising identifier. Versions 1.0.x showed a banner ad through Google AdMob; that code was removed.

### Optional anonymous usage counts

Only when a build is configured with a counting address, the app can send anonymous usage counts (for example, that a screen was opened). These contain no name, account, device identifier, advertising identifier or IP address and are stored only as daily totals. Builds without that address send nothing.

## What lives on your device

- Pill schedules and taken-today log
- Contacts (name, phone, relation, emergency flag)
- Notes
- Display settings (dark mode, text size preset)
- Premium state (which tier you bought, if any)

Nothing here leaves the device. There is no cloud sync. Uninstalling the app deletes all of it.

## In-App Purchases

Processed entirely by Apple App Store / Google Play Billing. Silver Suite receives a signed receipt containing only the product ID + purchase state, used to flip local flags. We never see your card, Apple ID, or Google account email.

## Phone calls

When you tap a contact's call button, Silver Suite invokes the system dialer via a standard `tel:` URL. We do not place the call, intercept it, or log it. Your phone's call history is the only place that records it.

## Flashlight / magnifier

- The flashlight toggles the camera light.
- The magnifier shows the live camera picture on screen so you can zoom, light and freeze it. Nothing is recorded or saved, and the picture never leaves the phone.

## SOS and texting

The SOS button opens the dialer for your local emergency number after you confirm. "Text my emergency contacts" opens your messaging app with a ready message; you press Send. Silver Suite does not send it and does not see your location.

## Permissions

| Permission | When | Why |
|---|---|---|
| Camera | Magnifier and flashlight | Live camera picture for zoom; nothing is recorded or saved. |
| Notifications | Pill reminders | Reminders you set, scheduled on the phone. |
| Run at start-up (Android) | After a restart | Puts pill reminders back. |
| Internet | Purchases, optional usage counts | Store purchases; usage counts only if a build sets a counting address. |
| Billing (Android: `com.android.vending.BILLING`) | On purchase | Talk to Play Billing. |

We request **nothing else**: no contacts, no calendar, no microphone, no location.

## Children

Silver Suite is designed for adults. It is not directed at children under 13 and we do not knowingly collect personal information from them.

## GDPR / California / Australia

- **Right to access**: everything is on your device.
- **Right to deletion**: uninstall the app.
- **Right to opt out of sale**: no sale happens — nothing to opt out of.
- **Right to object to automated decision-making**: no automated decisions are made.

Silver Suite processes no advertising identifier and no personal data on our servers.

## Changes

Material changes will be surfaced in-app before taking effect. The Effective Date at top will bump.

## Contact

Questions? **nalhamzy@gmail.com**.
