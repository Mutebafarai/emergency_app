# SEARN App Implementation Status

This document summarizes what is currently implemented in the Flutter app.

## App Overview

SEARN, the Smart Emergency Alert & Response Network, is a Flutter prototype for reporting and managing emergency alerts. It uses Firebase Authentication for accounts, Cloud Firestore for real-time alert and user data, Firebase Storage support for emergency images, device location services, shared preferences for local settings, and URL launching for map/SMS handoffs.

The app currently supports three roles:

- Citizen
- Responder
- Admin

Role-based routing happens after login in `lib/main.dart`. The app listens to Firebase authentication state, fetches the signed-in user's role from Firestore, and opens the correct dashboard.

## Implemented Features

### Authentication and Roles

- Users can sign up with email, password, full name, and confirm password.
- Users can log in with email and password.
- Login has a "Remember Me" option that saves email and password locally with `SharedPreferences`.
- Role assignment is handled by suffixes typed at signup:
  - `police999` creates a police responder account.
  - `fire999` creates a fire responder account.
  - `medic999` creates a medical responder account.
  - `admin` creates an admin account.
  - No suffix creates a citizen account.
- Login strips the same suffixes if a user accidentally enters them again.
- Users can log out from dashboards and settings.

### Citizen Dashboard

Implemented in `lib/screens/home_screen.dart`.

- Displays the main SEARN emergency screen.
- Shows a large animated SOS button.
- Tapping SOS sends a police alert.
- Long-pressing SOS sends a silent police alert.
- Provides large service buttons for:
  - Ambulance / medical
  - Fire
  - Police
- Service buttons open a report dialog where the user can add an optional reason.
- Alerts include:
  - Current user ID
  - Citizen name
  - Incident type
  - Latitude and longitude
  - Firestore server timestamp
  - Status
  - Silent alert flag
  - Optional reason
  - Optional image URL field
- After an alert is sent, the citizen sees an active alert status screen.
- The active alert screen updates in real time and shows whether the alert is broadcasted, acknowledged, or resolved.
- Citizens can cancel an active request, which marks it as resolved.

### Location Handling

Implemented in `lib/services/location_service.dart`.

- Checks whether location services are enabled.
- Requests location permission when needed.
- Handles denied and permanently denied permissions.
- Gets a high-accuracy current location before sending an alert.
- Provides a location stream with high accuracy and a 10-meter distance filter.

### Emergency History

Implemented in `lib/screens/history_screen.dart`.

- Citizens can view their own emergency records from Firestore.
- Records are listed with:
  - Emergency type
  - Silent marker
  - Status
  - Timestamp
  - Latitude and longitude
- Statuses are visually color-coded.
- Records can be deleted with either swipe-to-delete or the delete icon.
- Deletion uses a confirmation dialog.

### Emergency Contacts

Implemented in `lib/screens/contacts_screen.dart` and `lib/services/contact_service.dart`.

- Citizens can add emergency contacts with a name and phone number.
- Contacts are stored locally with `SharedPreferences`.
- Contacts can be deleted with confirmation.
- The app includes an `SmsService` that can open the device SMS app with selected recipients and a message, but this service is not currently wired into the citizen alert flow.

### Responder Dashboard

Implemented in `lib/screens/responder_home_screen.dart`.

- Responders see a real-time list of emergencies from Firestore.
- Alerts are filtered by responder type when the account has a responder type:
  - Police responders see police alerts.
  - Fire responders see fire alerts.
  - Medical responders see medical alerts.
- Dashboard shows counts for pending and resolved emergencies.
- New active alerts trigger a looping alarm sound from a remote audio URL.
- Responders can mute or unmute the alarm.
- Alert cards show:
  - Type
  - Silent alert marker
  - Status
  - Citizen name
  - Location coordinates
  - Optional reason
  - Optional attached image
- Responders can accept active alerts, which updates the status to `acknowledged`.
- Acknowledged alerts can be resolved from the responder dashboard.
- Responders can open the alert location in Google Maps.

### Admin Dashboard

Implemented in `lib/screens/admin_home_screen.dart`.

- Admins see all emergencies in real time.
- Admins can view analytics charts:
  - Bar chart for alerts by type.
  - Pie chart for resolved vs pending alerts.
- Admins can expand individual records to inspect:
  - Emergency type
  - Status
  - Time
  - Citizen name
  - Citizen coordinates
  - Responder name and coordinates when available
  - Optional attached image
- Admins can open citizen or responder coordinates in Google Maps.
- Admins can delete emergency records after confirmation.

### Settings and Theme

Implemented in `lib/screens/settings_screen.dart`.

- Shows the signed-in user's email.
- Provides a dark mode toggle.
- Persists dark mode preference with `SharedPreferences`.
- Uses a global `ValueNotifier<ThemeMode>` in `lib/main.dart` so theme changes apply across the app.
- Provides a logout action.

## Firebase Data Used by the App

### `users` Collection

Each user document is stored by Firebase Auth UID.

Fields currently written or read:

- `name`
- `email`
- `role`
- `createdAt`
- `responderType`

### `emergencies` Collection

Each emergency document is created when a citizen sends an alert.

Fields currently written or read:

- `userId`
- `citizenName`
- `type`
- `latitude`
- `longitude`
- `timestamp`
- `status`
- `isSilent`
- `reason`
- `imageUrl`
- `responderName`
- `responderId`
- `responderLat`
- `responderLng`

Current status values:

- `active`
- `acknowledged`
- `resolved`

## Main Files

- `lib/main.dart`: Firebase initialization, app theme, authentication wrapper, role-based routing.
- `lib/screens/login_screen.dart`: Login form, remember-me behavior, role-based navigation.
- `lib/screens/signup_screen.dart`: Registration and role assignment.
- `lib/screens/home_screen.dart`: Citizen dashboard and active alert tracking.
- `lib/screens/history_screen.dart`: Citizen emergency history.
- `lib/screens/contacts_screen.dart`: Local emergency contact management.
- `lib/screens/responder_home_screen.dart`: Responder alert dashboard.
- `lib/screens/admin_home_screen.dart`: Admin monitoring and analytics dashboard.
- `lib/screens/settings_screen.dart`: Account info, dark mode, logout.
- `lib/services/firebase_service.dart`: Firebase auth, Firestore alert/user operations, image upload helper.
- `lib/services/location_service.dart`: GPS permission and location retrieval.
- `lib/services/contact_service.dart`: Local contact persistence.
- `lib/services/sms_service.dart`: SMS intent helper.

## Implemented Dependencies

Key packages used by the app:

- `firebase_core`
- `firebase_auth`
- `cloud_firestore`
- `firebase_storage`
- `geolocator`
- `shared_preferences`
- `url_launcher`
- `audioplayers`
- `fl_chart`
- `intl`
- `image_picker`
- `permission_handler`

## Known Gaps and Notes

- The citizen image attachment UI is currently removed, although Firebase image upload support still exists in `FirebaseService`.
- `SmsService` exists but is not currently connected to emergency contact notifications.
- Responder location fields are supported in Firestore updates, but the current accept action only writes responder ID and name.
- The responder dashboard listens to all emergencies and filters locally by responder type.
- The app depends on Firebase and internet access for core alert functionality.
- Location accuracy depends on device hardware, permissions, and environment.
- There is a default Flutter widget test, but there is no broad automated test coverage for the implemented emergency flows yet.
