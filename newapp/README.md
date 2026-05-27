# Splittr (Expense Sharing App)

A modern, offline-first, Flutter web application for splitting expenses, sharing bills, and computing optimized group settlements.

## Prerequisites

Before running this project, ensure you have the following installed on your system:
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Ensure `flutter` is in your system PATH)
- [Node.js & npm](https://nodejs.org/) (Required for Firebase tools)
- [Firebase CLI](https://firebase.google.com/docs/cli) (Installed via `npm install -g firebase-tools`)

---

## 1. Running Locally (Development Mode)

For local development, the app connects to a **Local Firebase Emulator** instead of live Google servers. This ensures your development data stays isolated and doesn't incur cloud costs.

### Step 1: Start the Firebase Emulator
Open a terminal in the root directory of the project and start the emulator suite:
```bash
firebase emulators:start --project splitwise-demo-local
```
*Leave this terminal running in the background.* It hosts the local Firestore database and Authentication services.

### Step 2: Launch the Flutter App
Open a **second** terminal window in the root directory and run:
```bash
flutter run -d chrome --web-port=3000
```
This will compile the app and launch Chrome automatically. 

*(Note: The app is configured in `lib/main.dart` to look for the emulator by default using the `USE_FIREBASE_EMULATOR` flag).*

---

## 2. Deploying to Production (Live Web)

When you are ready to publish your app to the internet, follow these steps to deploy it to Firebase Hosting.

### Step 1: Disable the Emulator Flag
In your terminal, you will use a special flag to tell Flutter to compile the app for production (bypassing the local emulator).

### Step 2: Build the Web App
Run the following command to compile the Dart code into optimized HTML/JS:
```bash
flutter build web --dart-define=USE_FIREBASE_EMULATOR=false
```
*This creates a `build/web/` folder containing your compiled production website.*

### Step 3: Deploy to Firebase
Ensure you are logged into Firebase (`firebase login`), and push your built files to Firebase Hosting:
```bash
firebase deploy --only hosting
```

The terminal will print out a live **Hosting URL** (e.g., `https://splittr-3a3e0.web.app`). Your app is now live!

---

## Troubleshooting

- **ERR_BLOCKED_BY_CLIENT in Production:** If the deployed website fails to load data, ensure that you do not have aggressive Ad-Blockers (like Brave Shields or uBlock Origin) or Antivirus Web Shields active, as they often mistakenly block Firebase's real-time WebChannel connections.
- **Flutterfire Not Found:** If you ever need to reconfigure the Firebase project using the Dart CLI, ensure you run `dart pub global activate flutterfire_cli` and launch it using `dart pub global run flutterfire_cli:flutterfire configure`.
