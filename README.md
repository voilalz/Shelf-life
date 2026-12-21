<p align="center"><img src="docs/icon.png" width="96" alt="Shelf-life icon"></p>

# Shelf-life

A local-first Android app that turns every label into **one effective expiry date** and sends **one daily digest** before anything lapses.

Labels rarely give you a single date. A jar says *best before 12 MAR 2027* and *once opened, use within 5 days*. A Chinese snack prints *生产日期 2026-06-01* and *保质期 12个月* and leaves the maths to you. Cosmetics carry an *EXP 03/2028* and a *12M* open-jar symbol. Shelf-life reads all of it, works out the last good day for each rule, and keeps the earliest one.

## Features

- **Scan or type the label.** On-device OCR (ML Kit, Chinese and Latin scripts) reads a photo of the pack. You can also paste or type the text, or add rules by hand.
- **One effective date.** The date shown is the earliest of every rule on the item, with a line-by-line breakdown of how it was reached.
- **One digest a day.** At a time you choose, one notification lists what expires today, what is within your warning window, and what lapsed yesterday. Days with nothing new stay quiet.
- **Opening matters.** Mark an item opened with one tap and its "use within N days" rule starts counting.
- **Everything stays on the phone.** No account, no server. Release builds have no internet permission at all. Backups are plain JSON files saved wherever you choose.
- **In your language.** English, French, Simplified Chinese and Japanese, picked under **Settings → Language**. *System default* follows the phone. The digest notifications are written in the same language.

## How labels become a date

| Rule on the label | Example | Last good day |
| --- | --- | --- |
| Printed date | `Use by 24/12/2026`, `Best before 12 MAR 2027` | that day |
| Month-only date | `EXP 03/2028`, `Best before end MAR 27` | last day of that month |
| After opening | `Once opened use within 5 days`, `12M`, `开封后3天内食用` | opening day + 5 days |
| Production date + shelf life | `生产日期 2026-06-01` + `保质期 12个月` | production day + 12 months − 1 day (the production day is day one, as 保质期至 dates are printed) |
| From purchase | `Use within 3 days of purchase`, `Keeps 5 days` | purchase day + 3 days |
| Shop dates | `Sell by`, `Display until` | only used when nothing else gives a date |

The effective date is the **earliest** of these. Your own date, set in the editor, replaces them all (useful after freezing something).

The parser understands English, French, German, Spanish, Italian, Dutch and Portuguese wording, and Chinese, Japanese and Korean labels. It reads dates such as `28/12/2026`, `12-28-2026`, `2026.12.28`, `2026年12月28日`, `20261228`, `28DEC26`, `Dec 28, 2026`, `27.03.15` (Japanese yy.mm.dd), and partial dates such as `12/27` or `24 Dec`. All-number dates where either part could be the month follow the **date order** setting, and every assumption it makes is shown under the label.

## Languages

The app is translated into English, French (`fr`), Simplified Chinese (`zh-Hans`) and Japanese (`ja`). The choice lives in **Settings → Language**:

- **System default** uses the first language in the phone's list that the app has, and English otherwise. A phone set to Traditional Chinese gets its next language, or English, as Android does for apps without Traditional Chinese; 简体中文 can still be picked by hand.
- The language only changes what the app says. Labels are read in every supported language whatever you pick, and the date order for all-number dates keeps following the phone's region, since it depends on where a label was printed.
- Scheduled digests are reworded when the language changes, including when the phone's language changes while the app follows it. The notification channel is renamed in Android's settings too.
- Restoring a backup with **Replace** keeps this phone's language.

Strings live in `lib/src/l10n/`: `shelf_strings.dart` declares every message and the logic that picks between them, and each language implements them in one file. There is no code generation: a language that misses a message does not compile. To add a language, add it to `AppLanguage` in `lib/src/domain/settings.dart`, write `strings_xx.dart` (copy an existing one), and add it to `stringsFor` and to `AppLanguageLocale.locale`. Material's own widgets (date picker, time picker, tooltips) are already translated through `GlobalMaterialLocalizations` from `material_ui`.

## The daily digest

- Sent at most once a day, at the time you pick (default 08:00).
- An item first appears *N* days before its effective date (default 2, adjustable per item), again each day after, on the day itself, and once more the day after it lapses.
- Items that lapsed earlier are counted in a digest that is sent anyway, but never trigger one on their own.
- Digests are computed ahead from your shelf and scheduled with Android's alarm manager for the next 45 days. The schedule is rebuilt on every change and every time the app opens, and survives reboots.
- Up to Android 11 the digest fires on the minute. From Android 12 it uses inexact alarms, which need no special permission and arrive within an hour of the set time.
- **Daily digest** in the app shows exactly what each upcoming notification will say.

## Install

Grab the APK from a [release](../../releases) or from the latest run of the **Build** workflow (artifact `shelf-life-apk`), then open it on your phone and allow installing from that source. Android 7.0 (API 24) or newer, on an ARM phone (all mainstream phones). To include x86_64 as well, drop `--target-platform` from the build command.

On first save, Android 13+ asks to allow notifications; the digest needs them. Some phone makers stop background alarms for apps they consider idle; if digests go missing, see [dontkillmyapp.com](https://dontkillmyapp.com) for your phone.

## Build it yourself

Requirements: Flutter 3.50.3 (stable), JDK 17, Android SDK with platform 37.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The APK lands in `build/app/outputs/flutter-apk/app-release.apk`.

### Signing

Builds are signed with `android/app/debug.keystore`, a **shared development key that is public on purpose**: it lets every build, from CI or any machine, install over the previous one without losing data. It offers no protection, so do not use it for anything you distribute widely.

To sign with your own private key instead, create one and either add `android/key.properties` (git-ignored):

```properties
storeFile=/absolute/path/to/release.jks
storePassword=...
keyAlias=...
keyPassword=...
```

or add these GitHub Actions secrets: `SHELFLIFE_KEYSTORE_BASE64` (the keystore, base64-encoded), `SHELFLIFE_KEYSTORE_PASSWORD`, `SHELFLIFE_KEY_ALIAS`, `SHELFLIFE_KEY_PASSWORD`. Android will not install a build signed with a different key over an existing one, so export a backup, uninstall, install, and import when you switch.

### Continuous integration

`.github/workflows/build.yml` runs on every push:

- **Analyze and test**: `flutter analyze` and the unit and widget tests.
- **Build APK**: a release APK uploaded as the `shelf-life-apk` artifact. On the default branch it also refreshes a **draft** release called *Latest build*, visible only to maintainers, so the newest APK is always one tap away. Pushing a tag such as `v1.0.0` publishes a public release with the APK attached.

## Project layout

```
lib/
  main.dart                     app start-up
  src/domain/                   pure Dart, fully unit tested
    calendar_date.dart          time-zone-free day arithmetic
    label_rule.dart             the rule types and their JSON
    label_parser.dart           label text -> rules
    effective_date.dart         rules -> one effective date, urgency
    digest.dart                 what each daily digest says, and when
    item.dart, settings.dart, date_text.dart
  src/data/shelf_store.dart     JSON file storage, backup format, merging
  src/services/                 notifications and on-device OCR
  src/state/shelf_controller.dart
  src/ui/                       Material screens
test/                           parser, engine, digest, storage and widget tests
```

## Privacy

Shelf-life stores its data in one JSON file in the app's private storage. Photos are read on the device and the camera copy is deleted after reading. Release builds remove the internet permission, so neither the app nor its libraries can send anything anywhere. Backups go only where you save them.
