# Mobile release checklist

## Billing and policy boundary

The iOS and Android store builds keep book purchases consumption-only. A user signs in with the same Firebase-backed account used on the web, and the API decides whether that account has premium or purchased-content access.

Book and membership checkout run on the Flutter website under `https://mfni.church/portal/`. The Android Play release uses reader access. It shows content already available to the signed-in account and hides native links to digital checkout. Test this mode with `--dart-define=PLAY_STORE_BUILD=true`. Directly distributed builds can use `--dart-define=PLAY_STORE_BUILD=false --dart-define=ENABLE_NATIVE_WEB_CHECKOUT=true` when appropriate.

The mobile **Give** icon opens a bottom sheet with donation information and the website address. Tapping the emphasized address copies it to the clipboard; it does not open checkout. Books and membership use the same copyable address styling and explain that website purchases become available under the same account. Giving checkout stays on the website. Purchased PDFs can be downloaded from **My Library** and reopened from **Downloads** under the same account.

## Version 1.0.2 (build 3)

- Android update: `release/mission-for-nation-v1.0.2+3.aab` for package `church.mfni.app`.
- Web portal: `release/mfni-web-portal-v1.0.2+3.zip`. Extract its contents directly into the existing `portal/` directory under the `mfni.church` document root, replacing the previous web build. Do not create an extra `build/web/` directory inside `portal/`.
- Normal **Sign out** now affects the current device. It no longer revokes every other device's Firebase session. Explicit server revocation is still honored.
- Startup waits for Firebase's persisted session before choosing the first page. Missing or corrupt optional profile/token caches no longer force a valid Firebase session back to sign-in.
- After replacing the portal build, reload it with Ctrl+F5. Check sign-in, refresh, book checkout, membership checkout, donation checkout, and use of the same account in the Android app. This is a frontend release; no backend files changed for this update.

This is appropriate only if the store submission is treated as a reader/media app that lets users access content purchased elsewhere. If the app starts selling digital subscriptions or individual digital books/audio inside the app, implement Apple In-App Purchase and Google Play Billing instead; do not reuse the Chapa web checkout in those builds. Store policy and regional availability must be rechecked during submission because Apple and Google can change storefront rules.

## Required configuration

1. Set `API_BASE_URL` to the cPanel API, including `/api`.
2. Deploy the current cPanel backend with `GET /api/books/:id/content` and `DELETE /api/auth/account`. The deployment source for this release is the Desktop backend. Extract the portal ZIP into `portal/` under the `mfni.church` document root. To rebuild it, run `flutter build web --release --base-href /portal/` and upload the contents of `build/web`. Include the privacy and deletion pages at the root of that build. Add `mfni.church` to Firebase Authentication's authorized domains as needed for web sign-in. Configure cPanel to use `PAYMENT_RETURN_URL=https://mfni.church/portal/#/payment-result` and include `https://mfni.church` in the existing CORS origins.
3. Match the Android application ID and iOS bundle identifier to the apps already distributed under your developer accounts. For App Links set `ANDROID_APP_PACKAGE` and `ANDROID_APP_SHA256_FINGERPRINTS` on the backend using the actual distributed signing certificate, including the Play app-signing certificate for Play builds. For Universal Links set `IOS_ASSOCIATED_APP_ID` to the App ID prefix and bundle identifier, separated by a period. Enable Associated Domains on the Apple App ID and regenerate the provisioning profile. Add the Firebase `GoogleService-Info.plist` to the Xcode Runner target so it loads the same Firebase project as web.
4. Confirm Firebase has Android and iOS apps registered for those exact identifiers and replace the generated Firebase config files if needed.
5. Configure production Chapa credentials, MongoDB, Firebase Admin credentials, CORS origins, HTTPS, and a persistent `UPLOAD_DIR` on cPanel. Set `UPLOAD_PUBLIC_URL` to the HTTPS `/uploads` prefix served by the backend. Never commit `.env` or service-account JSON.

## Build and sign the Android App Bundle

1. Use the package name already registered in Play Console for an update. For a first release, select a permanent package name such as `church.mfni.app`.
2. Register the exact package in the existing Firebase project and place its client file at `android/app/src/release/google-services.json`. Use the downloaded Android client configuration for the release package.
3. For an update, use the existing Play upload key. For a first release, create a dedicated key in a private folder. Back up the keystore and its password separately. Copy `android/key.properties.example` to `android/key.properties`, then set the package, keystore path, alias, and passwords.

   ```sh
   keytool -genkeypair -v -storetype PKCS12 -keystore mission-for-nation-upload.p12 -alias upload -keyalg RSA -keysize 2048 -validity 10000
   ```

4. Use a build number higher than the last Google Play upload. The first build can use the number in `pubspec.yaml`. Build from the Flutter project directory.

   ```sh
   flutter build appbundle --release --dart-define=API_BASE_URL=https://app.mfni.church/api --dart-define=PLAY_STORE_BUILD=true --dart-define=ENABLE_NATIVE_WEB_CHECKOUT=false
   ```

5. Upload `build/app/outputs/bundle/release/app-release.aab` to **Internal testing** after signing and verification. Enable Play App Signing. Use its app-signing SHA-256 fingerprint for the payment App Link, along with the permanent package, in the backend environment. A Play-installed app uses Google's app-signing certificate.

For Codemagic, select the Android Play workflow in the repository root's `codemagic.yaml`. It builds from `frontend/`. Add the upload key with the reference `mission_for_nation_upload`. The `android_release` group supplies `ANDROID_APPLICATION_ID`, `ANDROID_GOOGLE_SERVICES_JSON` as the file's contents, and optionally `ANDROID_BUILD_NUMBER`.

See [Android app signing](https://developer.android.com/studio/publish/app-signing) and [Codemagic Android signing](https://docs.codemagic.io/yaml-code-signing/signing-android/).

## Cloud iOS build and signing

You do not need a Mac locally. Codemagic can build on a hosted macOS runner. Create an Apple Developer Program membership, an App Store Connect app record, and an App Store Connect API key. Add the key, issuer ID, and key ID to Codemagic, then let Codemagic manage the distribution certificate and provisioning profile for the registered bundle ID. For a manual setup, upload a distribution certificate and App Store provisioning profile instead.

## Validation before claiming store readiness

- In Firebase Cloud Messaging, configure the APNs key for the signed iOS app and enable Push Notifications for its Apple App ID and provisioning profile. On Android and iOS, verify a test notification received with the app open, in the background, and after reopening it by tapping the alert. Confirm the inbox keeps the opened alert after a restart and uses the current account.
- Start a live session in the dashboard with the YouTube video ID and check the Home indicator and its YouTube link. Set the backend's optional `YOUTUBE_DATA_API_KEY` to verify the selected video’s actual broadcast status. Check that a stopped or ended stream shows the offline service panel.
- Run `flutter analyze` and `flutter test` on CI.
- Test registration, email verification, login, logout, profile updates, subscription refresh, library access, offline book reading, offline audio playback, expired entitlements, and network failures on real Android and iOS devices.
- In **Teachings → Downloads**, test progress, cancel, removal, and playback after reopening the app in airplane mode. Check that a different account starts with its own library and that Files and Downloads on the device do not list the audio. Earlier app versions stored teaching downloads without an owner or license. Users can download those teachings again after updating.
- Verify Chapa web checkout, callback verification, duplicate callback idempotency, amount checks, and account-to-purchase association against production-like data.
- Confirm both public `/.well-known` files on `app.mfni.church` return HTTPS 200 with JSON and without redirects. Test **Open in app** on a fresh installation and with the app already open. Test as signed out, on a device without the app, and by reopening the app manually after a test payment.
- Confirm the public portal URLs display **Privacy policy** and **Delete your account**. The hosting site's fallback can return HTTP 200 with the ministry home page when a portal file is missing. Check the document root and the site's rewrite rules if this happens.
- On a disposable test account, request deletion in **Profile → Delete account** and through the website. Confirm sign-out, loss of paid access, cleanup of associated profile and activity data, and preservation of financial references without the original account ID. Confirm the same account can no longer sign in.
- For Android, verify the final App Bundle targets API 36 or above and check 16 KB support for every 64-bit native library. Confirm with an Android 16 device and a 16 KB emulator or device. Test starting, pausing, and stopping audio while the screen is locked. See [target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878) and [16 KB compatibility](https://developer.android.com/guide/practices/page-sizes).

## Play Console app content

| Field | Use |
| --- | --- |
| Privacy policy | `https://mfni.church/portal/privacy.html` |
| Account deletion | `https://mfni.church/portal/delete-account.html` |
| Support email | Add the ministry's monitored address to both the listing and the published privacy policy |
| App access | Supply a verified test login that can open free and premium teachings and My Library. Include precise reviewer steps. Use a dedicated member account with sample content and no admin access. |
| Foreground service | Declare `mediaPlayback`. Link a video showing a user starting teaching audio, locking the phone, and pausing and stopping from the media controls. |
| Data safety | Confirm account name, email, phone, identifiers, optional profile photo, registrations, likes, payment and donation history, and notification tokens. Distinguish device storage from collected data. Check Firebase, YouTube, and website payment data against their actual flows. |
| Listing and declarations | Review the included Play icon and add a feature graphic and screenshots from the release build. Complete the target audience, content rating and ads declarations based on the shipped features. |

## Store listing draft

**App name** — Mission For Nation

**Short description** — Listen to teachings, read books, and follow Mission For Nation events.

**Full description**

Listen to teachings from Mission For Nation, follow live services, and keep up with upcoming ministry events. Browse published testimonies and save teachings for later.

Sign in to use your member library. Download eligible teachings for offline listening and read books already available to your account. Some teachings and books require an existing membership or purchase.

The `assets/images/app_icon.png` source and generated launcher icons use the supplied singer artwork. Add a 1024 × 500 feature graphic and capture screenshots on the signed Android build with a reviewer account. See [Google Play's listing graphics requirements](https://support.google.com/googleplay/android-developer/answer/9866151).

## Data safety worksheet

Use this inventory when completing the form. Check how the configured Firebase and YouTube services handle data in the distributed build before submitting the form.

| Play data type | Observed use |
| --- | --- |
| Name, email address, phone number and user IDs | Registration, sign-in, profile and membership access. |
| Photos | A member can optionally upload a profile photo to the cPanel backend. |
| Purchase history | The app reads membership and book transactions linked to the signed-in account. Limited financial references are retained for reconciliation after deletion. |
| App interactions | The backend records event registrations and testimony likes. The testimony draft and offline library are stored on the device. |
| Device or other IDs | The app sends a Firebase messaging token to the backend when a signed-in member allows push notifications. Review Firebase's own collection for installation and authentication data. |
| Website payment data | The website sends checkout information to Chapa. Review the Play form's rules on webviews and externally handled payments against the shipped Android configuration. |

Test the signed Play build through Internal testing. For a personal account created after November 13, 2023, check the Closed testing requirement and apply for production access after the required test. Confirm the public policy pages load without signing in and that the deletion form works in a browser with no app installed. See [Play app review](https://support.google.com/googleplay/android-developer/answer/9859455), [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469), [account deletion](https://support.google.com/googleplay/android-developer/answer/13327111), [foreground services](https://support.google.com/googleplay/android-developer/answer/13392821), and [testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465).
