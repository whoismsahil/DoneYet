# Done Yet?

A calm, hand-drawn reminders app for iPhone and iPad, built for people with ADHD.

Done Yet? keeps one thing in front of you at a time — on your Home Screen, as a widget you can tick
off without opening the app. No streaks, no scores, no noise: just "did you do the thing yet?"

---

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Getting started](#getting-started)
- [Running on your own iPhone](#running-on-your-own-iphone)
- [Project structure](#project-structure)
- [Architecture](#architecture)
- [Testing](#testing)
- [Configuration](#configuration)
- [Known limits](#known-limits)

---

## Features

### Reminders
- **Type it the way you'd say it.** "Pay rent tomorrow at 5pm", "water plants every day",
  "buy milk in groceries" — the day, time, repeat and list are picked out of the title as you type.
- **Repeats:** daily, weekly, monthly, yearly, every N days, or chosen weekdays.
- **Lists** (e.g. Groceries, Work) with colours, reordering and per-list sections.
- **Today** view with a day strip and a month calendar.
- **History** of the last 24 hours, with restore.

### Staying on track
- **Escalating nudges:** a follow-up alert 15 minutes after a reminder if it's still not done.
- **App icon badge:** counts only what needs attention — missed reminders and undated ones, outside lists.

### Widgets and system
- **Interactive Home Screen widget** (small, medium, large, extra large, extra large portrait):
  show one reminder or a whole list, and tick it off right from the widget. A little pet pops when you finish.
- **Control Center / Lock Screen control** that opens straight into "add a reminder".
- **Shortcuts & Siri:** an "Add Reminder" action that understands the same natural-language titles.
- **iPad:** layouts and widgets adapt to iPad sizes.

### Personalisation
- Accent colours, alternate app icons, widget pets, light/dark appearance.
- Optional sign-in (email or Sign in with Apple) and a Pro tier via StoreKit 2.

---

## Requirements

| | |
| --- | --- |
| Xcode | 27 or later |
| iOS / iPadOS | 27.0 or later |
| Language | Swift (SwiftUI) |
| Dependencies | [supabase-swift](https://github.com/supabase/supabase-swift) (Swift Package Manager, resolved by Xcode) |

---

## Getting started

```bash
git clone https://github.com/whoismsahil/DoneYet.git
cd DoneYet
open "Done Yet?.xcodeproj"
```

1. In Xcode, pick the **Done Yet?** scheme and an iPhone or iPad simulator.
2. Press **Run** (⌘R). Swift packages download on the first build.
3. To try the widget, long-press the Home Screen, tap **Edit → Add Widget**, and search for "Done Yet".

---

## Running on your own iPhone

1. Plug in your device and select it as the run destination.
2. In **Signing & Capabilities**, choose your team for both the **Done Yet?** and
   **DoneYetWidgetExtension** targets.
3. Both targets must share the App Group `group.DoneYet.Done-Yet-` — the app and widget read the
   same data through it. If you change the bundle identifier, change the App Group to match in both
   entitlements files.

> With a free Apple ID ("Personal Team"), apps expire after 7 days and must be reinstalled from Xcode.
> Sign in with Apple and iCloud need a paid Apple Developer account.

---

## Project structure

```
Done Yet?/
├── App/              App entry point, root tab view, navigation, SwiftData container
├── DesignSystem/     Colours, fonts, shared components, widget face/layout
├── Features/
│   ├── Home/         Reminders list (grouped by list)
│   ├── Today/        Day strip and month calendar
│   ├── History/      Last 24 hours of completions
│   ├── ReminderEditor/  Add/edit sheet with smart title parsing
│   ├── Groups/       Create, edit and reorder lists
│   ├── Settings/     Accent colour, app icon, pets, account
│   ├── Pro/          Paywall
│   ├── Auth/         Sign-in sheet
│   └── Common/       Hand-drawn rows, checkboxes, empty states
├── Models/           Reminder, ReminderGroup, CompletionRecord (SwiftData)
├── Services/         ReminderService, RecurrenceService, SmartTitleParser,
│                     notifications, purchases, auth
└── Shared/           Code shared with the widget: App Intents, notifications,
                      widget models, pets, App Group constants

DoneYetWidget/        Widget, Control Center control, widget configuration intents
Done Yet?Tests/       Unit tests (Swift Testing)
Tools/                Script that renders the alternate app icons
supabase/             SQL for the account-deletion function
```

---

## Architecture

- **SwiftUI** for every screen; **SwiftData** for storage.
- **One shared store.** The SwiftData store lives in the App Group container, so the app, the widget
  and App Intents all read and write the same data.
- **`ReminderService`** is the single place reminders are created, changed and completed. Every save
  reschedules notifications, updates the badge, reloads widgets, and tells the app (across processes,
  via a Darwin notification) that data changed.
- **`RecurrenceService`** holds the pure date logic for repeats; **`SmartTitleParser`** reads days,
  times, repeats and list names out of a title.
- **WidgetKit + App Intents** power the interactive widget, the Control Center control and the
  Shortcuts action.
- **StoreKit 2** for Pro purchases; **Supabase** for optional sign-in.

---

## Testing

Run the unit tests from Xcode (⌘U), or from the command line:

```bash
xcodebuild test -scheme "Done Yet?" -destination "platform=iOS Simulator,name=iPhone 17"
```

Tests cover the title parser, recurrence rules, reminder service (badge, lists, history restore),
widget copy and layout fitting, and accent colour contrast.

---

## Configuration

| Setting | Where |
| --- | --- |
| App Group | `AppGroupConstants.identifier` and both `.entitlements` files |
| Pro product IDs and free limits | `Services/PurchaseService.swift` (`ProProductID`, `ProLimits`) |
| Pro enforcement | `ProLimits.enforceLimits` — `false` unlocks everything during development |
| Supabase project | `Services/SupabaseService.swift` (publishable key only; never ship the service-role key) |

---

## Known limits

- iOS lets an app keep 64 scheduled notifications. With nudges, each timed reminder can use up to
  three, so with more than about 21 timed reminders only the soonest alerts are scheduled.
- English only for natural-language titles.
