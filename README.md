# My Health Records

A personal health record app for Android, iOS and the web, for launch in Canada and the USA. It is built with Flutter and Firebase (Montreal region).

The app covers:
- records and uploaded documents
- eye prescriptions
- medications, purchases and reminders
- measurements with trend charts
- appointments
- sourced wellness information
- export, account deletion and an activity log

The app is a personal record and reminder tool. It does not diagnose, prescribe or give medical advice, and it is not an emergency service.

## Run

```sh
flutter pub get
flutter run -d chrome --dart-define=DEMO=true   # demo mode, no Firebase needed
flutter test                                     # widget, flow and accessibility tests
```

Demo mode keeps everything in memory, and any email and password will sign in. Don't enter real health information in demo mode.

Demo mode only works in debug builds, because its in-memory Firebase fakes refuse to run in profile and release builds. To share a demo as static files, use `flutter build web --debug --dart-define=DEMO=true`.

To use a real Firebase project, replace `lib/firebase_options.dart` (run `flutterfire configure`). Then deploy the rules and the account-deletion function:

```sh
firebase deploy --only firestore:rules,storage,functions,hosting
```

## Security and privacy

- **Access**
  - Owner-only Firestore and Storage rules (`firestore.rules`, `storage.rules`).
  - Uploads are limited to PDF and image files under 20 MB.
  - Rules tests: `cd rules-tests && npm install && npm test`. This needs Java for the emulators.
  - Account deletion function test: `cd functions && npm install`, then `cd ../rules-tests && npm run test:functions`.
- **Audit log**
  - Append-only. Entries must use server time and store actions and record ids only, never health values.
  - Opening files and creating exports are logged.
- **Sessions**
  - Automatic sign-out after 15 minutes without activity.
  - The password is required again for account deletion and password changes.
- **Account deletion**
  - Runs in a Cloud Function (`functions/index.js`) with admin rights.
  - It removes all Firestore data, the uploaded files and the sign-in account.
- **Exports**
  - The user chooses what's included and sees it before the file is created.
  - Output is a ZIP with HTML, JSON, CSV and the original files.
- **Analytics and logging**
  - The app has no analytics or crash-reporting SDKs, so no record content leaves Firebase.
- **Web hosting**
  - Sends HSTS, `nosniff`, `X-Frame-Options: DENY`, `no-referrer` and `no-store` headers (`firebase.json`).
- **Firebase defaults**
  - Firebase encrypts data in transit (TLS) and at rest.

## Reminders and phone notifications

On Android and iOS, medication and appointment reminders are scheduled as local notifications (`flutter_local_notifications`). Nothing is sent through a server.
- The plan is rebuilt whenever reminders, medications or appointments change, and when the app is reopened (`lib/widgets/notification_sync.dart`). It covers the next 7 days, up to 60 notifications, which stays under the iOS limit of 64.
- Notification text never names a medication, dose, provider or reason, because it can show on a locked screen. Tapping one opens Today or the appointment.
- All pending notifications are cleared on sign-out and account deletion.
- On the web, reminders show inside the app only.
- Delivery depends on the phone's settings and can be a few minutes late (Android inexact alarms). The reminder screen says so.

## Accessibility

`test/accessibility_test.dart` checks every main screen against Flutter's tap-target, label and text-contrast guidelines. It also checks that nothing overflows on a 320-point-wide phone at 200% text size.

## Before launch (from the SRS)

- Clinical review of the wellness articles (`reviewedOn` in `lib/content/wellness_articles.dart`).
- Retention, backup and breach-notification policies.
- Regulatory assessment for each region.
- Test phone notifications on real Android and iOS devices, including after a restart and with battery saving on.
