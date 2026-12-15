# Turning on the free AI features (Gemini)

The app code is ready. It only needs a key, which is supplied when you build, never stored in the source.

## 1. Get a free key
Open Google AI Studio (aistudio.google.com), sign in with a Google account, choose **Get API key**, create a key,
and copy it.

## 2. Put it in a file the app build reads
In the project root (next to `pubspec.yaml`):
1. Copy `env.json.example` to `env.json`
2. Paste your key into `GEMINI_API_KEY`
3. Add the line `env.json` to your `.gitignore` so it is never committed or shared

## 3. Run or build WITH the file
```
flutter run --release --dart-define-from-file=env.json
flutter build appbundle --release --dart-define-from-file=env.json
```
If you run without `--dart-define-from-file`, the AI screens say AI is not set up. That is the most common reason AI "does nothing".

## 4. Check it works
Open AI Diagnosis, type "maize leaves have ragged holes and sawdust-like droppings", and submit. You should get a diagnosis in a few seconds.

| Message on screen | Meaning |
|---|---|
| AI features are not set up in this version of the app | The build had no key (step 3) |
| The AI service rejected the request... key may be invalid | Key copied wrongly or revoked |
| The AI service is busy (usage limit reached) | Free quota used up; wait a minute |
| The AI model is currently unavailable | None of the model names worked for your key; set `GEMINI_MODEL` in env.json to a model shown in AI Studio |

## Security note
A key inside an app can be extracted by someone determined. For a public release use the proxy in `tools/gemini-proxy`
and set `GEMINI_PROXY_URL` in env.json instead (leave `GEMINI_API_KEY` empty).
