<div align="center">
  <img src="assets/medicare_logo_png.png" alt="MediCare Logo" width="120" />
  <h1>MediCare</h1>
  <p><strong>Smart Medicine Reminder &amp; Family Care</strong></p>
  <p>A Flutter healthcare application for smart medication reminders, dose adherence tracking, and family caregiver coordination.</p>
  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-%5E3.12.0-0175C2?logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/State-GetX-8A2BE2" alt="GetX" />
    <img src="https://img.shields.io/badge/Backend-Firebase%20Auth%20%26%20Firestore-FFCA28?logo=firebase&logoColor=black" alt="Firebase" />
    <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20Web-3DDC84" alt="Platforms" />
    <a href="https://github.com/musama-dev/Medicare/releases/tag/v1.0.0"><img src="https://img.shields.io/badge/Release-v1.0.0%20APK-2563EB?logo=android&logoColor=white" alt="Release APK" /></a>
  </p>
</div>

---

## The Problem & Solution

Managing multiple daily medications—especially across different schedules or for elderly family members—leads to missed doses, inconsistent tracking, and anxiety for remote caregivers.

**MediCare** addresses this in a single workflow:
- **Structured Scheduling:** Automatically expands daily, weekly, or per-weekday custom prescriptions into a concrete timeline of individual doses.
- **Multi-Layer Alerts:** Combines offline Android system alarms, OneSignal cloud push notifications, and automated caregiver emails so reminders still fire when the app is closed.
- **Connected Family Care:** Links patient and caregiver accounts via unique invite codes (`MC-XXXXXXXX`), mirroring assigned medicines and dose history in real time via Cloud Firestore.
- **Offline Continuity:** Caches Firestore collections locally in `GetStorage` so schedules remain accessible even without an active network connection.

---

## Screenshots

### Launch, Onboarding & Authentication

| Splash Screen | Welcome & Onboarding | Sign In | Create Account |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/splash.jpeg" width="200" alt="Splash Screen" /> | <img src="docs/screenshots/welcome.jpeg" width="200" alt="Welcome Screen" /> | <img src="docs/screenshots/login.jpeg" width="200" alt="Sign In Screen" /> | <img src="docs/screenshots/register.jpeg" width="200" alt="Create Account Screen" /> |

### Dashboard, Navigation & Medication Tracking

| Dashboard | Navigation Drawer | My Medicines | Medicine History |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/dashboard.jpeg" width="200" alt="Dashboard Screen" /> | <img src="docs/screenshots/drawer.jpeg" width="200" alt="Navigation Drawer" /> | <img src="docs/screenshots/medicines.jpeg" width="200" alt="My Medicines Screen" /> | <img src="docs/screenshots/history.jpeg" width="200" alt="Medicine History Screen" /> |

### Family Care, Alerts, Settings & Privacy Lock

| Family & Caregivers | Notification Center | Profile & Settings | Privacy Lock (PIN) |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/family.jpeg" width="200" alt="Family Members Screen" /> | <img src="docs/screenshots/notifications.jpeg" width="200" alt="Notification Center" /> | <img src="docs/screenshots/profile.jpeg" width="200" alt="Profile & Settings Screen" /> | <img src="docs/screenshots/privacy_lock.jpeg" width="200" alt="Privacy Lock Screen" /> |

---

## Key Features

### Authentication & Privacy
- Email/password registration and login via Firebase Authentication with password strength validation (8+ characters, number, and symbol) and a mandatory `emailVerified` gate before dashboard access.
- Password reset via email and in-app password change with Firebase credential re-authentication.
- Optional **Privacy Lock** at startup supporting a 4-digit local PIN and device biometrics (fingerprint/face via `local_auth`).
- "Remember Me" email persistence and Base64-compressed profile photos (`400x400`, JPEG quality `65`) synced to Firestore without requiring Firebase Storage.

### Medication Scheduling & Adherence
- Full CRUD for medicines (`Tablet`, `Capsule`, `Syrup`, `Drops`, `Injection`, `Other`) with start/end dates, dosage, and intake instructions.
- Three schedule modes: **Daily**, **Weekly** (selected weekdays), and **Custom** (independent dose counts and times per weekday), with live schedule preview before saving.
- Dose-by-dose tracking (`Upcoming`, `Taken`, `Missed`) on the Medicine Details timeline plus one-tap **Take** actions on the Dashboard, Reminders list, and notification action buttons.
- Searchable, filterable reminders (`All`, `Upcoming`, `Taken`, `Shared`) and Adherence History with status and date-range filters plus completion percentage metrics.

### Multi-Channel Alerts & Notification Center
- Insistent Android local alarm notifications (`alarmClock` mode, system alarm ringtone, vibration, `fullScreenIntent`) with direct **Mark Taken** and **Snooze 10m** actions.
- Configurable notification preferences: master push toggle, reminder lead time (`5`, `10`, `15`, or `30` minutes early), missed-dose 30-minute follow-ups, and family alerts.
- In-app Notification Center with category filters (`All`, `Upcoming`, `Missed`, `Family`, `Reminders`), unread badge indicator, and atomic batch "Mark All Read".

### Family & Caregiver Coordination
- Add family profiles with relation badges and access roles (`Caregiver`, `Full Access`, `View Only`).
- Generate collision-checked invite codes (`MC-XXXXXXXX`) and send branded HTML invitation emails via EmailJS.
- Accept invites via code or deep-link query/path (`?invite=...` or `/invite/...`), syncing the member's personal medicines and history while excluding third-party family records.
- Automatic medicine and dose-log mirroring to connected family accounts (`linkedUid`), triggering real-time alarm updates on the recipient's device.

---

## Tech Stack

| Layer | Technology / Package | Purpose in MediCare |
| :--- | :--- | :--- |
| **Framework & Language** | Flutter (Material 3), Dart `^3.12.0` | Cross-platform UI (Android & Web) and application logic |
| **State, DI & Routing** | `get` (`^4.6.6`) | Global dependency injection (`Bindings`), reactive `AuthController` (`Obx`/`.obs`), named routes (`AppPages`), snackbars, and dialogs |
| **Local Storage** | `get_storage` (`^2.1.1`) | Per-user offline Firestore cache, notification preferences, remembered email, privacy PIN, and OneSignal/EmailJS deduplication keys |
| **Authentication** | `firebase_auth` (`^7.1.0`) | Email/password auth, email verification enforcement, password reset, and credential re-authentication |
| **Cloud Database** | `cloud_firestore` (`^7.2.0`) | NoSQL cloud storage (`users/{uid}/...` and `family_invites/{code}`) and real-time `.snapshots()` medicine sync |
| **Local Alarms** | `flutter_local_notifications` (`^17.2.4`), `timezone` (`^0.9.4`) | Timezone-aware scheduled local alarms, notification channels, action buttons, and Android boot rescheduling |
| **Cloud Push** | `onesignal_flutter` (`^5.2.5`), `http` (`^1.2.0`) | Device push registration (`uid`/`email` tags) and scheduled cloud pushes via OneSignal REST API (`send_after`) |
| **Transactional Email** | EmailJS REST API via `http` (`^1.2.0`) | Branded HTML family invitation emails and caregiver dose reminder alerts |
| **Device Capabilities** | `local_auth` (`^3.0.4`), `image_picker` (`^1.2.4`) | Biometric unlock (fingerprint/face) and gallery/camera profile picture capture |
| **Typography** | `google_fonts` (`^8.2.1`) | `Inter` font family applied across the app theme |

---

## Architecture

MediCare follows a **layered MVC + Service** architecture using GetX for dependency injection (`Bindings`), named routing (`AppPages` / `AppRoutes`), and reactive authentication state (`AuthController`).

- **Views (`lib/screens/`, `lib/widgets/`):** Render UI and handle user interaction. Auth screens, Dashboard header/avatar, Profile, Privacy Lock, and Navigation Drawer read reactive user state from `AuthController` via `Get.find` and `Obx`. Feature screens (`DashboardScreen`, `MedicineRemindersScreen`, `HistoryScreen`, `FamilyMembersScreen`, `NotificationsScreen`) also interact directly with `FirestoreService.instance` using `StatefulWidget` (`setState`) alongside route-level GetX controllers in `lib/controllers/`.
- **Controllers & Bindings (`lib/controllers/`, `lib/bindings/`):** `InitialBinding` registers permanent service singletons and `AuthController` at startup; route-specific bindings register feature controllers lazily via `Get.lazyPut`.
- **Services (`lib/services/`):** Encapsulate Firebase Auth, Cloud Firestore (plus `GetStorage` offline cache), Local Notifications, OneSignal Push, and EmailJS behind singleton/service classes.
- **Models (`lib/models/`):** Immutable Dart models (`UserModel`, `MedicineReminder`, `ScheduledDose`, `CustomDaySchedule`, `MedicineHistory`, `FamilyMember`, `AppNotificationItem`) with `toMap()`, `fromMap()`, `copyWith()`, and schedule-generation logic.

### System Architecture Diagram

```mermaid
flowchart TD
    UI["Views & Widgets\n(lib/screens, lib/widgets)"]
    Routes["GetX Routing & Bindings\n(AppPages, InitialBinding, *_binding)"]
    Controllers["GetX Controllers\n(AuthController + Feature Controllers)"]
    Models["Data Models\n(UserModel, MedicineReminder,\nScheduledDose, FamilyMember, History)"]

    subgraph Services["Service Layer (lib/services)"]
        AuthSvc["FirebaseAuthService"]
        FireSvc["FirestoreService\n(Singleton + Realtime Sync)"]
        LocalNotif["NotificationService\n(Local Alarms + Channels)"]
        OneSig["OneSignalService\n(SDK + REST API)"]
        EmailSvc["EmailService\n(EmailJS REST API)"]
    end

    subgraph External["Storage & External Platforms"]
        FBAuth[("Firebase Auth")]
        Firestore[("Cloud Firestore")]
        LocalCache[("GetStorage\n(Offline Cache & Prefs)")]
        OSAlarm["Android AlarmManager /\nLocal Notifications"]
        OSCloud["OneSignal Cloud"]
        EmailJS["EmailJS API"]
    end

    UI --> Routes
    UI --> Controllers
    UI -.->|"Direct CRUD & Stream"| FireSvc
    Routes --> Controllers
    Controllers --> Services
    Services --> Models

    AuthSvc --> FBAuth
    AuthSvc --> Firestore
    FireSvc --> Firestore
    FireSvc --> LocalCache
    FireSvc --> LocalNotif
    FireSvc --> OneSig
    LocalNotif --> OSAlarm
    OneSig --> OSCloud
    OneSig --> EmailSvc
    EmailSvc --> EmailJS
```

### Data Flow Diagram (Medicine Save, Realtime Sync & Caregiver Mirroring)

```mermaid
flowchart LR
    User(["User / Caregiver"]) --> AddUI["AddMedicineScreen\nGenerates ScheduledDose list"]
    AddUI --> Save["FirestoreService.saveMedicine()"]

    Save --> Cache[("GetStorage Cache\ncache_{uid}_medicines")]
    Save --> OwnDoc[("Firestore\nusers/{uid}/medicines/{id}")]
    Save --> CloudPush["OneSignalService\nscheduleMedicineCloudAlarms()"]
    Save -->|"If familyMemberId has linkedUid"| MirrorDoc[("Firestore\nusers/{linkedUid}/medicines/{id}")]

    OwnDoc -->|"ref.snapshots().listen()"| Sync["startRealtimeMedicineSync()"]
    MirrorDoc -->|"Family Member's Active Stream"| MemberSync["Recipient App\nAuto-Reschedules Local Alarms"]

    Sync --> UpdateCache[("Refresh GetStorage Cache")]
    Sync --> LocalSched["NotificationService\nscheduleAllMedicines()"]
    Sync --> DashUI["DashboardScreen setState()"]
```

### Folder Structure

```text
medicarereminderapp/
├── android/
│   └── app/
│       ├── build.gradle.kts                # Google Services plugin & coreLibraryDesugaring
│       ├── google-services.json            # Android Firebase configuration
│       └── src/main/AndroidManifest.xml    # Alarm, boot receiver, biometric & notification permissions
├── assets/                                 # App logo and 3 onboarding carousel images
├── docs/
│   └── screenshots/                        # App screenshots featured in README
├── lib/
│   ├── main.dart                           # App bootstrap (Firebase, GetStorage, Notifications, OneSignal, GetMaterialApp)
│   ├── firebase_options.dart               # FlutterFire config (Android & Web)
│   ├── bindings/                           # InitialBinding + 6 route-level GetX bindings
│   ├── controllers/                        # AuthController + 6 feature GetX controllers
│   ├── models/
│   │   ├── medicine_models.dart            # MedicineReminder, ScheduledDose, CustomDaySchedule, MedicineHistory, FamilyMember, AppNotificationItem
│   │   └── user_model.dart                 # UserModel with Base64 photo support
│   ├── routes/
│   │   ├── app_routes.dart                 # Centralized route path constants
│   │   └── app_pages.dart                  # GetPage definitions and bindings
│   ├── screens/                            # 18 screens + shared UI helpers (app_widgets.dart)
│   ├── services/
│   │   ├── email_service.dart              # EmailJS REST client & HTML email templates
│   │   ├── firebase_auth_service.dart      # Firebase Auth & initial user doc creation
│   │   ├── firestore_service.dart          # Firestore CRUD, realtime sync, offline cache & family mirroring
│   │   ├── notification_service.dart       # Local alarms, channels, action handlers & in-app alarm modal
│   │   └── onesignal_service.dart          # OneSignal SDK init, tag targeting, scheduled pushes & caregiver alerts
│   ├── theme/
│   │   └── app_theme.dart                  # AppColors, AppTheme (light/dark) & AppThemeController
│   └── widgets/
│       ├── app_navigation_drawer.dart      # Side navigation drawer with live user profile
│       └── app_navigation_pane.dart        # NavigationRail component for wider layouts
├── test/
│   └── widget_test.dart                    # Widget & unit tests (WelcomeScreen, UserModel, schedule generator)
├── firebase.json                           # FlutterFire CLI platform mapping
└── pubspec.yaml                            # Dependencies and asset declarations
```

---

## How Reminders Work

MediCare combines **three delivery layers** (plus a foreground modal) so reminders remain reliable across foreground, background, and terminated states:

| Layer | Implementation | What Triggers It | Delivery Behavior |
| :--- | :--- | :--- | :--- |
| **1. Local Device Alarms** | `NotificationService.scheduleMedicineAlarms()` (`flutter_local_notifications` + `timezone`) | Saving/editing a medicine, Dashboard load, or any `FirestoreService.startRealtimeMedicineSync()` snapshot update | Schedules up to 3 local alerts per dose time: (a) exact-time insistent alarm (`alarmClock` mode, system alarm tune, `fullScreenIntent`, `Mark Taken` & `Snooze 10m` buttons), (b) optional early lead-time reminder (`5–30 min`), and (c) optional 30-min missed-dose check. Survives reboots via `ScheduledNotificationBootReceiver`. |
| **2. In-App Foreground Timer** | `Timer` inside `MedicineRemindersScreen` / `MedicineController` | Active medicine reminders loaded while the app is open in the foreground | Fires `NotificationService.showInAppAlarmDialog()` (modal with **Mark as Taken**, **Snooze 10m**, **Dismiss**) and calls `OneSignalService.triggerMedicineTimeAlerts()`. |
| **3. OneSignal Cloud Push** | `OneSignalService.scheduleMedicineCloudAlarms()` & `sendMedicinePushNotification()` | Saving/updating a medicine (`saveMedicine`), Dashboard alarm sync (`syncCloudAlarmsIfNeeded`), or caregiver medicine mirroring | POSTs scheduled notifications (`send_after` in UTC) to `https://api.onesignal.com/notifications` filtered by user `uid` / `email` tags for both the patient and connected caregivers (`sharedReminders: true`). Stores OneSignal notification IDs in `GetStorage` and cancels them via `HTTP DELETE` if marked taken or deleted. |
| **4. EmailJS Caregiver Alerts** | `EmailService.sendCaretakerEmail()` & `sendFamilyInviteEmail()` | (a) Foreground dose timer triggering `triggerMedicineTimeAlerts()` -> `sendCaretakerAlert()`, or (b) adding/inviting a family member in `FamilyMembersScreen` | Sends branded HTML emails via `https://api.emailjs.com/api/v1.0/email/send`. Caregiver dose emails are deduplicated once per medicine/time/day/email using `GetStorage`. |

### Reminder Execution Flow

```mermaid
sequenceDiagram
    participant App as MediCare App
    participant FS as Cloud Firestore
    participant Local as Local Notifications
    participant OS as OneSignal API
    participant EJS as EmailJS API

    App->>FS: saveMedicine(medicine)
    FS-->>App: Realtime snapshot (.snapshots())
    App->>Local: zonedSchedule() [Exact Alarm + Lead + Missed Check]
    App->>OS: POST /notifications (send_after = dose time, tag: uid)

    Note over Local,OS: At Scheduled Dose Time
    Local-->>App: Rings Android Alarm (Mark Taken / Snooze 10m)
    OS-->>App: Delivers Cloud Push (even if app is closed)

    opt App Open in Foreground (Timer Fires)
        App->>App: showInAppAlarmDialog()
        App->>OS: triggerMedicineTimeAlerts()
        OS->>EJS: POST /api/v1.0/email/send (Caretaker HTML Alert, deduped daily)
    end

    Note over App,FS: User Taps "Mark Taken"
    App->>FS: saveMedicine(status: 'Taken') + logMedicineHistory()
    App->>Local: cancelMedicineAlarms(id)
    App->>OS: DELETE /notifications/{scheduledId}
```

---

## Setup & Running Locally

### Prerequisites
- **Flutter SDK** compatible with **Dart `^3.12.0`** (tested on Flutter `3.47.7` / Dart `3.13.5`)
- **Android Studio / Android SDK** with **JDK 17** (`coreLibraryDesugaring` is enabled in `android/app/build.gradle.kts`)
- A **Firebase** project (Authentication with Email/Password enabled + Cloud Firestore)
- Optional for cloud push & emails: **OneSignal** account and **EmailJS** account

### 1. Clone & Install Dependencies
```bash
git clone https://github.com/musama-dev/Medicare.git
cd Medicare
flutter pub get
```

### 2. Configure Firebase
1. Install and run the FlutterFire CLI to connect your own Firebase project (Android & Web):
   ```bash
   flutterfire configure
   ```
   This updates `lib/firebase_options.dart` and `android/app/google-services.json`.
2. In the **Firebase Console**, enable:
   - **Authentication → Sign-in method → Email/Password**
   - **Cloud Firestore** (create a database and configure security rules for `users/{uid}` and `family_invites/{code}`).

### 3. Configure OneSignal
1. Set your OneSignal App ID in `lib/services/onesignal_service.dart` (`oneSignalAppId = '<YOUR_ONESIGNAL_APP_ID>'`).
2. Never hardcode your OneSignal REST API key. Pass it at run/build time via `--dart-define`:
   ```bash
   flutter run --dart-define=ONESIGNAL_REST_API_KEY=<YOUR_ONESIGNAL_REST_API_KEY>
   ```

### 4. Configure EmailJS
In `lib/services/email_service.dart`, replace `serviceId`, `templateId`, and `userId` with your own EmailJS credentials (`<YOUR_SERVICE_ID>`, `<YOUR_TEMPLATE_ID>`, `<YOUR_PUBLIC_KEY>`). In your EmailJS template, bind `{{{message_html}}}` (or `{{message}}`) and `{{to_email}}`.

### 5. Run, Test & Build
```bash
# Run on Android device/emulator (without cloud push REST key)
flutter run

# Run with OneSignal REST API key enabled
flutter run --dart-define=ONESIGNAL_REST_API_KEY=<YOUR_ONESIGNAL_REST_API_KEY>

# Run static analysis and tests
flutter analyze
flutter test

# Build Android release APK
flutter build apk --release --dart-define=ONESIGNAL_REST_API_KEY=<YOUR_ONESIGNAL_REST_API_KEY>
```

---

## Engineering Challenges

These challenges are directly reflected in the codebase and commit history:

1. **Reliable Android Alarms Across OS Versions:** Android 12+ restricts exact alarms and older APIs lack `java.time`. `NotificationService` implements a 3-tier scheduling fallback (`AndroidScheduleMode.alarmClock` → `exactAllowWhileIdle` → `inexactAllowWhileIdle`), requests Android 13+ runtime notification/exact-alarm permissions after an Activity attaches (`ensurePermissions()`), enables `coreLibraryDesugaring` in Gradle, and registers `ScheduledNotificationBootReceiver` in `AndroidManifest.xml` to restore alarms after device restarts.
2. **Offline Caching of Firestore-Specific Types:** Storing raw Firestore maps in `GetStorage` fails on `Timestamp` and `FieldValue` objects. `FirestoreService` implements a recursive `_toJsonSafe()` serializer that converts Firestore types into ISO-8601 strings for per-user local caching (`cache_${_uid}_$collection`), with automatic fallback when offline.
3. **Cross-Account Family Sync Without Data Leakage:** Syncing a family member's medicines into a caregiver's workspace risks leaking third-party family records or allowing an invited member to pull the inviter's private data. `FirestoreService` guards against this by blocking self-invites, skipping medicines that already carry a `familyMemberId`, prefixing inviter profiles with `inviter_` (which blocks reverse syncing), and mirroring medicine updates/deletes/history exclusively to the resolved `linkedUid`.
4. **Preventing Duplicate Caregiver Alerts:** Because foreground timers and screen reloads can re-evaluate upcoming schedules, `OneSignalService.sendCaretakerAlert()` writes a per-day composite deduplication key (`email_sent_<medicineId>_<YYYYMMDD>_<time>_<email>`) in `GetStorage`, and `scheduleMedicineCloudAlarms()` cancels prior scheduled OneSignal notification IDs before queueing updated times.
5. **Profile Photos Without Cloud Storage Overhead:** To keep deployment lightweight without Firebase Storage, `ProfileSettingsScreen` resizes picked images to `400x400` at `65%` JPEG quality, Base64-encodes them into the user's Firestore document (`photoBase64`), and decodes them cleanly inside `UserAvatar` with an initials fallback.

---

## Known Limitations & Future Improvements

### Current Known Limitations
- **Partial GetX Controller Adoption:** `AuthController` is wired end-to-end with `Obx`, while feature screens (`DashboardScreen`, `MedicineRemindersScreen`, `HistoryScreen`, `FamilyMembersScreen`, `NotificationsScreen`) still manage state via `StatefulWidget` (`setState`) and direct `FirestoreService.instance` calls instead of consuming their corresponding GetX controllers exclusively.
- **Unwired Dark Mode & Duplicate Palette:** `AppTheme.darkTheme` and `AppThemeController` exist in `lib/theme/app_theme.dart`, but `lib/main.dart` builds a standalone light `ThemeData` and `AppColors` is duplicated across `lib/screens/app_widgets.dart` and `lib/theme/app_theme.dart`.
- **Client-Side External API Calls:** OneSignal REST scheduling and EmailJS requests are executed directly from the Flutter client. Caregiver dose emails also depend on the foreground `Timer` firing while the app is open.
- **Quick-Take Dose Sync Granularity:** Marking a medicine as taken from the Dashboard/Reminders quick toggle updates the top-level `medicine.status` rather than updating each individual entry in the `doses` array (individual dose updates happen on `MedicineDetailsScreen`).
- **Platform & Release Readiness:** FlutterFire is configured for **Android and Web only** (no `ios/` setup), `android/app/build.gradle.kts` still uses the `debug` signing config and `com.example.medicarereminderapp` application ID for release builds, and test coverage currently consists of 3 tests in `test/widget_test.dart`.

### Future Improvements *(Planned)*
- **Planned:** Migrate all feature screens fully onto their existing GetX controllers (`DashboardController`, `MedicineController`, `FamilyController`, `HistoryController`, `NotificationController`) and unify navigation on GetX named routes.
- **Planned:** Move OneSignal REST scheduling and caregiver email dispatch to **Firebase Cloud Functions** so secrets never touch the client and caregiver emails fire reliably even when the app is terminated.
- **Planned:** Consolidate `AppColors` into `lib/theme/app_theme.dart` and connect `AppThemeController` in `main.dart` to enable full Light/Dark theme switching.
- **Planned:** Add iOS FlutterFire configuration, a production Android release keystore/application ID, Firestore security rules versioned in-repo (`firestore.rules`), and expanded unit/widget/integration tests.

---

## Author

**Muhammad Usama**
- GitHub: [@musama-dev](https://github.com/musama-dev)
- Release APK: [MediCare v1.0.0](https://github.com/musama-dev/Medicare/releases/tag/v1.0.0)
