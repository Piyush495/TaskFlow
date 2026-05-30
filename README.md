# TaskFlow

> The to-do app that bills you for procrastination — by the minute.

TaskFlow is a cross-platform productivity app that turns deadlines into real consequences. Miss a deadline by 7 minutes? That's `7 × your per-minute rate` added to your accrued fine. Built with Flutter for **macOS** and **web**.

---

## Why TaskFlow?

Most to-do apps let you snooze, drag, and ignore tasks without friction. TaskFlow adds the friction back. You set a per-minute fine rate in any currency, and every late second compounds. The dashboard shows you exactly how much your procrastination is costing — today, this week, and overall.

---

## Features

- **Fine Engine** — Configure a per-minute rate in any currency; fines accrue from the deadline until the task is marked done.
- **Dashboard Analytics** — Completion rate, accrued fines, delayed minutes, and weekly paid-vs-unpaid trends at a glance.
- **Today's Focus** — Today's tasks sorted by deadline with live delay tracking and priority tiers (Extreme / Moderate / Low).
- **Native Reminders** — System notifications via `flutter_local_notifications` plus a macOS menu bar service so deadlines find you outside the app.
- **Tags & Priorities** — Organize tasks the way you actually think about them.
- **Daily Payment Prompt** — End-of-day check-in asking whether you actually paid yesterday's fine (the accountability loop only works if you log it).
- **Light & Dark Themes** — A clean, opinionated design system tuned for both.
- **Cross-Platform** — Single Flutter codebase running on macOS and the web.

---

## Tech Stack

- **Framework:** Flutter (Dart SDK `^3.11.5`)
- **State & Storage:** Local persistence via `shared_preferences`
- **Notifications:** `flutter_local_notifications` + `timezone` + `flutter_timezone`
- **UI:** `google_fonts` (Plus Jakarta Sans), custom donut + line chart painters
- **Networking:** `http` (for auth + subscription services)
- **Platforms:** macOS, Web

---

## Getting Started

### Prerequisites

- Flutter SDK `3.11.5` or newer
- For macOS builds: Xcode + CocoaPods
- For web builds: Chrome

### Install

```bash
git clone <your-repo-url>
cd todo_app
flutter pub get
```

### Run

```bash
# Web (Chrome)
flutter run -d chrome

# macOS
flutter run -d macos
```

### Build

```bash
# Web release
flutter build web --release

# macOS release
flutter build macos --release
```

---

## Project Structure

```
lib/
├── main.dart                       # Entry point
├── models/
│   ├── task.dart                   # Task model (priority, tags, deadline, delay calc)
│   └── fine_settings.dart          # Fine rate + currency config
├── screens/
│   ├── auth/                       # Login flow
│   ├── home/                       # Dashboard, workspace, paywall
│   ├── home_screen.dart            # Tab shell
│   ├── onboarding_screen.dart
│   └── fine_screen.dart
├── services/
│   ├── task_storage.dart           # Persisted task list
│   ├── fine_settings_storage.dart  # Persisted fine config
│   ├── fine_payment_storage.dart   # Daily payment log
│   ├── deadline_reminder_service.dart
│   ├── native_notification_service.dart
│   ├── menu_bar_task_service.dart  # macOS menu bar integration
│   ├── extenzy_auth_service.dart
│   ├── extenzy_payment_service.dart
│   └── subscription_service.dart
├── theme/
│   ├── theme_controller.dart
│   └── app_palette.dart
└── widgets/
    └── add_task_dialog.dart
```

---

## How the Fine Engine Works

Each `Task` carries an optional `deadlineAt`. When a task is past its deadline and not yet completed, the app computes:

```
delayMinutes = (completedAt ?? now) - deadlineAt   // clamped at 0
fineAccrued  = delayMinutes × FineSettings.ratePerMinute
```

The dashboard aggregates this across all tasks for the current week, splitting totals into **paid** and **unpaid** buckets based on the daily payment log. At the end of each day, you get a prompt to record whether you actually settled yesterday's fine — the accountability loop only closes when you log it honestly.

---

## Roadmap

- [ ] iOS + Android builds
- [ ] Cloud sync across devices
- [ ] Recurring tasks
- [ ] Stripe-backed real fine payments (donate to charity on miss)


