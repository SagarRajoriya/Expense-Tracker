# Expense Tracker (Flutter + Android Home Screen Widget)

A modern Material 3 expense tracker built with Flutter, Provider and SQLite (`sqflite`),
including a native Android home screen widget written in Kotlin.

## Features

- Home screen with total spent, scrollable expense list and a "+" button
- Friendly empty state when there are no expenses
- Add / edit expense form with validation (title, amount, category, date, payment method, notes)
- Delete with confirmation dialog; total updates automatically
- **Export to Excel** — saves all expenses to an `.xlsx` file in any folder you choose
- **Import from Excel** — reads an `.xlsx` file, shows a preview (including problem rows) and adds the expenses;
  expenses that already exist are skipped, so importing the same file twice is safe
- Local persistent storage (SQLite) — data survives app restarts
- Light and dark themes (follows the system setting)
- **Native Android home screen widget** showing the total spent, with a "+" button that opens
  the app directly on the Add Expense screen. The widget is refreshed after every add, edit or delete.

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.27 or newer (Dart 3.6+)
- Android Studio (or the Android command-line tools) with an Android SDK installed
- JDK 17 (bundled with recent Android Studio versions)
- An Android device (USB debugging on) or an Android emulator

Check your setup with:

```bash
flutter doctor
```

## Setup

```bash
cd expense_tracker
flutter pub get
```

`flutter pub get` also creates `android/local.properties` (pointing to your Flutter and Android SDKs)
and the Gradle wrapper scripts if they are missing.

## Run the app

```bash
flutter devices          # list connected devices / emulators
flutter run              # run in debug mode on the selected device
```

## Build the APK

```bash
flutter build apk --release
```

The APK is written to:

```
build/app/outputs/flutter-apk/app-release.apk
```

Install it on a connected device with:

```bash
flutter install
# or
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

The release build is signed with the debug key so it works out of the box.
Configure your own keystore in `android/app/build.gradle` before publishing to the Play Store.

## Add the home screen widget

1. Install and open the app once (add an expense if you like).
2. Go to your Android home screen and **long-press** an empty area.
3. Tap **Widgets**.
4. Find **Expense Tracker** and long-press the **Expense Total** widget.
5. Drag it onto your home screen (it can be resized).

Using the widget:

- It shows the total amount spent and the number of expenses.
- Tap the **+** button to open the app straight on the **Add Expense** screen.
- Tap anywhere else on the widget to open the app.
- It updates automatically whenever you add, edit or delete an expense in the app.

## Export / import Excel

Tap the **table icon** (top right of the home screen):

- **Export to Excel** opens Android's "Save as" dialog. Pick a folder (Downloads, Google Drive, ...) and
  the file `expenses_YYYYMMDD_HHmm.xlsx` is saved there. Exporting with no expenses saves a blank
  template you can fill in.
- **Import from Excel** opens Android's file picker. Choose an `.xlsx` file, review the preview, and tap **Import**.

No storage permissions are needed because the system file dialogs are used.

Expected sheet layout (first row = headers):

| Title | Amount | Category | Date | Payment Method | Notes |
|-------|--------|----------|------|----------------|-------|
| Lunch | 250.50 | Food | 2026-03-14 | UPI | With team |

- **Required columns:** Title, Amount, Date. Category, Payment Method and Notes are optional.
- **Category:** Food, Travel, Shopping, Bills, Entertainment, Health, Other (unknown values become Other).
- **Payment Method:** Cash, UPI, Card, Other (unknown values become Other).
- **Date:** real Excel dates, or text like `2026-03-14`, `14/03/2026` or `14 Mar 2026`.
- **Amount:** a number greater than 0 (text such as `₹1,200.00` also works).
- Rows with a missing title, invalid amount or invalid date are skipped and listed in the preview.

## Detect expenses from SMS (Android)

Turn it on in **Settings** (gear icon, top right) > **Detect expenses from SMS**. Android will ask for
SMS and notification permission.

- When a bank, UPI or card **debit** SMS arrives, you get an **"Add this expense?"** notification.
- Tap it: the Add Expense screen opens with **only the amount filled in** (taken from the SMS).
  You choose the title, category, payment method and notes; the date defaults to today.
- It works even when the app is closed. Only the amount is read; the SMS is not stored or uploaded.
- Ignored: OTPs, credits and refunds, failed or upcoming payments, promotions, and messages from
  plain phone numbers (bank alerts come from names like `AX-HDFCBK`).

**If the SMS permission is blocked** (common on Android 13-15 for apps installed from an APK):
open the app's **App info**, tap the **⋮** menu, choose **Allow restricted settings**, then go to
**Permissions > SMS > Allow** and switch the setting on again.

**Testing without a real SMS**
- In Settings, tap **Send a test notification** (appears once the feature is on).
- On the emulator, send a fake SMS from a name sender:
  `adb emu sms send HDFCBK "Rs.250.00 debited from A/c XX1234 on 11-12-26. UPI Ref 123456. Avl Bal Rs 4500.00"`
  (or use Android Studio > Emulator **Extended controls > Phone > SMS**; the sender must contain letters).

Note: Google Play only allows SMS permissions for default-SMS apps and a short list of exceptions, so this
feature is intended for sideloaded / personal builds.

## Project structure

```
lib/
  main.dart                    App entry point, theme, widget-action handling
  models/                      Expense, ExpenseCategory, PaymentMethod
  database/database_helper.dart  SQLite access (sqflite)
  providers/expense_provider.dart  State management (Provider) + widget sync
  screens/                     HomeScreen, ExpenseFormScreen
  widgets/                     TotalCard, ExpenseTile, EmptyState, delete dialog
  services/widget_service.dart  MethodChannel bridge to the Android widget
  services/excel_service.dart   Build / parse .xlsx files (excel package)
  services/file_service.dart    Native save / open file dialogs (MethodChannel)
  services/sms_service.dart     SMS detection on/off + permissions (MethodChannel)
  screens/settings_screen.dart  Settings (SMS detection switch)
  utils/                       Theme and formatters
android/app/src/main/
  kotlin/com/example/expense_tracker/
    MainActivity.kt            Flutter activity, MethodChannels (widget + file dialogs)
    ExpenseWidgetProvider.kt   Android App Widget (AppWidgetProvider)
    SmsReceiver.kt             Incoming SMS -> notification
    SmsParser.kt               Finds the amount in debit alert SMS
    SmsExpenseNotifier.kt      "Add this expense?" notification
  res/layout/expense_widget.xml     Widget layout
  res/xml/expense_widget_info.xml   Widget metadata
  AndroidManifest.xml          Widget receiver registration
```

## How widget sync works

After every database change, `ExpenseProvider` sends the formatted total and expense count over the
`com.example.expense_tracker/widget` MethodChannel. `MainActivity.kt` stores them in
`SharedPreferences` and asks `ExpenseWidgetProvider` to redraw all widget instances.
The "+" button launches `MainActivity` with an `add_expense` extra, which Flutter picks up
(on cold start via `getInitialAction`, or while running via `onWidgetAction`) and opens the Add Expense form.

## Run the tests

```bash
flutter test
```

## Troubleshooting

- **`flutter.sdk not set in local.properties`** — run `flutter pub get` (or `flutter create --platforms=android .`) once.
- **Widget shows ₹0.00** — open the app once; the widget updates as soon as the app loads data.
- **Gradle / JDK errors** — make sure `flutter doctor` reports no Android toolchain issues and that JDK 17 is used.
