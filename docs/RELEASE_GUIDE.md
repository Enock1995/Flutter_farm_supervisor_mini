# AgricAssist ZW — Release Guide

Everything here matches the code in this bundle. Items marked **YOU** need your action.

## 1. Apply the bundle

Extract over your project (overwrite when asked). It contains `lib/`, `android/`, `tools/`,
`docs/` and `website/`. Then:

```
flutter clean
flutter pub get
```

**YOU, by hand (not in the bundle):**
- In `lib/config/app_config.dart` delete the `claudeApiKey` and `adminPhoneNumber` lines (nothing reads them any more). Do the same in `app_config.example.dart`.
- Rotate the Paynow integration key and the old Claude API key (they were inside the zip you shared).
- Make sure `android/key.properties` and `android/app/agricassist-release-key.jks` are never committed or shared. **Back up the .jks and its passwords somewhere safe. If you lose them you cannot update the app.**

## 2. Gemini AI (choose one)

The app reads the key at build time, never from source. The default model is `gemini-3.5-flash-lite`
(change with `--dart-define=GEMINI_MODEL=...` if Google retires it).

**A. Proxy (recommended):** deploy `tools/gemini-proxy/worker.js` (steps are in the file), then build with
`--dart-define=GEMINI_PROXY_URL=https://agricassist-gemini.<you>.workers.dev`. The key stays on the server.

**B. Key in the app (simple):** build with `--dart-define=GEMINI_API_KEY=your_key`. Anyone who unpacks the
app can extract this key. Only use it for testing.

Things to know:
- Free-tier quota is per Google project, not per user. All farmers share it (at the last check,
  Flash-Lite allowed about 15 requests per minute). It will run out as users grow; plan for paid billing.
- On the free tier Google may use submitted content to improve its products. The updated privacy policy says this.
- With no define, the AI screens show "AI features are not set up in this version of the app".

## 3. Test on your phone (release mode)

```
flutter run --release --dart-define=GEMINI_PROXY_URL=https://...
```

Your personal builds can also promote you to national admin once (no one else can):

```
flutter run --release --dart-define=GEMINI_PROXY_URL=https://... --dart-define=ADMIN_BOOTSTRAP_PHONE=07XXXXXXXXX
```

Never use `ADMIN_BOOTSTRAP_PHONE` in the Play Store build.

Check on the phone: registration (Shona/Ndebele greyed "Coming soon"), no trial banner, About shows Privacy Policy and
Terms links, AI diagnosis/yield/chat, Weather and Irrigation advice, Profile > "Set now" security question,
forgot-password flow, Profile > Delete account (use a throwaway account).

## 4. Build the Play Store bundle

Bump the build number in `pubspec.yaml` for every upload (`version: 1.0.0+1` becomes `1.0.0+2`, and so on).

```
flutter build appbundle --release --dart-define=GEMINI_PROXY_URL=https://...
```

Output: `build/app/outputs/bundle/release/app-release.aab`.

What was set for you: app name "AgricAssist ZW"; application ID `zw.co.sirenockscortechnologies.agricassistzw`
(permanent once published); `compileSdk` and `targetSdk` of at least 36 (Google Play requires API 36 for new apps
and updates since 31 August 2026); signing from `key.properties`.
If `key.properties` is missing the bundle is debug-signed and Google Play will reject it.

Permissions in the manifest: INTERNET, ACCESS_NETWORK_STATE, ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION.
Location is used only for the farm GPS point and the SOS feature. Camera and gallery use the system picker.

Launcher icons are already generated. The splash screen is Flutter's default launch screen followed by the in-app splash.

## 5. Website

Upload both files in `website/` to `https://www.sect.co.zw/projects/agricassist/`:
`privacy-policy.html` (replaces the old one) and `terms-and-conditions.html`.
The privacy policy has a `#delete-account` section; use `.../privacy-policy.html#delete-account` as the account deletion link.

## 6. Play Console answers

**App access:** all functionality available without special access (users create a free account).
**Ads:** No.
**Target audience:** 18 and over (keeps you outside the Families policy).
**Content rating (IARC):** utility / reference app; no violence, sexual content, gambling, drugs or user-to-user sharing.
**Privacy policy URL:** `https://www.sect.co.zw/projects/agricassist/privacy-policy.html`
**Account deletion:** yes, in-app (Profile > Delete account), link as in section 5.
**Permissions:** location (foreground only) is optional and used for the farm GPS point and SOS.

**Data safety.** Google counts data as "collected" only when it leaves the device. Your account and farm records stay on the
device, so they are not collected. What leaves the device is what the AI features send to Google. Declare:

| Data type | Collected | Shared | Purpose | Optional |
|---|---|---|---|---|
| Photos (diagnosis photo) | Yes | Yes, with Google (Gemini) | App functionality | Yes |
| Other in-app messages (chat text) | Yes | Yes, with Google | App functionality | Yes |
| Other user-generated content (farm details in AI requests) | Yes | Yes, with Google | App functionality | Yes |

Also: data is encrypted in transit (HTTPS); users can request deletion (account deletion section above, plus note that
AI requests already sent to Google are handled under Google's terms). The free Gemini tier lets Google use inputs to improve
its products, so treat it as "shared". Re-check these answers in Play Console against the final build; they are your declarations to make.

**Store listing text**

Title: `AgricAssist ZW`

Short description (80 max): `Farm records, weather, crop and livestock guidance and AI help for Zimbabwe.`

Full description:

```
AgricAssist ZW is a farming companion built for Zimbabwean farmers.

KEEP YOUR FARM IN ORDER
- Record crops, livestock, finances, labour, soil tests and irrigation plots
- Generate farm reports from your own records
- Farm calendar and input calculators

STAY AHEAD OF THE WEATHER
- Forecasts for your district
- AI-generated weather and irrigation advice

PROTECT YOUR CROPS AND ANIMALS
- Pest and disease guide for common Zimbabwean crops and livestock
- AI diagnosis from a description or photo
- Ask the farming assistant a question

STAY INFORMED
- Agricultural news from Zimbabwean outlets
- Knowledge base of farming practices

FREE TO USE. Your records are stored on your own phone. English now; Shona and Ndebele coming soon.

Important: AgricAssist ZW gives general guidance only. Always confirm treatments, chemicals and animal health decisions with your
Agritex officer, a veterinarian or the product label.
```

**Graphics (YOU):** icon 512x512 PNG, feature graphic 1024x500, at least 2 phone screenshots (take them on your phone in release mode).

**Account note:** if your Play developer account is a personal account created after November 2023, Google may require a closed test
(about 12 testers for 14 days) before you can publish to production. Check the Dashboard in Play Console.

## 7. Known limits (read before release)

- News feeds: I could not test-fetch the feeds from my environment. Dead feeds are skipped automatically. Check the News screen on your phone, and remove or replace any outlet that never loads.
- Pest and disease data: I removed carbofuran (highly toxic, banned in many countries) and corrected the FMD vaccination wording. I did not verify every product and dose against Zimbabwe's pesticide registry. Items still worth checking with Agritex: dimethoate use and its weekly repeat vs 14-day pre-harvest interval (bean stem maggot), lambda-cyhalothrin rates, and registration of every named product.
- Vet Services, Mudhumeni and Market Prices are hidden by flags in `lib/config/feature_flags.dart`.
- Release builds are not code-shrunk (kept off to avoid untested R8 issues).
