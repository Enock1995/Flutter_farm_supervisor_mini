# Free AI setup (Gemini, Groq, OpenRouter)

The app has real clients for three free AI providers. It tries them in order and automatically uses the next one when a
provider is busy, out of quota or down. **You need only one key. More keys = more reliability**, because free quotas are small.

Model names are NOT hard-coded: providers retire models every few months, so each client asks the provider which models
exist and picks a suitable one by itself (and a different one for photos).

## 1. Get free keys (about 2 minutes each, no card)
| Provider | Where | Notes |
|---|---|---|
| Google Gemini | aistudio.google.com, then **Get API key** | Best for photo diagnosis. Free tier is rate limited. |
| Groq | console.groq.com, then **API Keys** | Very fast. Text answers (photos only if Groq currently offers a vision model). |
| OpenRouter | openrouter.ai, then **Keys** | Many free models (names end in `:free`). Extra safety net. |

## 2. Test on your own phone first (no rebuild)
1. Log in as the national admin and open **Profile > AI settings (admin)**.
2. Paste a key, tap **Save key**.
3. Tap **Test all providers**. Each provider shows a green tick or the exact error.
4. Try an AI feature.

Keys saved this way live only on that phone.

## 3. Build the keys into the app for farmers
```
cp env.json.example env.json      (then fill in your keys; add env.json to .gitignore)
flutter run --release --dart-define-from-file=env.json
flutter build appbundle --release --dart-define-from-file=env.json
```

## Reading the test results
| Message | Meaning / fix |
|---|---|
| `401` or `403` / API key not valid | Key copied wrongly, or revoked. Create a new one. |
| `429` or quota / rate limit | Free limit reached. Wait, or add another provider's key. |
| `User location is not supported` | That provider blocks your country. Use another provider, or route Gemini through the proxy in `tools/gemini-proxy` (`GEMINI_PROXY_URL`). |
| `no suitable free model found` | The provider has no free model right now. Try again later or add another key. |
| `network problem` | No internet or the service is blocked on that connection. |

## Security and cost
- Free-tier keys with no payment method attached cannot create a bill. The risk of an extractable key is only that someone
  uses up your free quota, not a charge. Do not attach billing to these keys.
- If a key is abused, delete it in the provider's console and publish an update with a new one.
- Each phone is also limited to 20 AI answers per day (`AI_DAILY_LIMIT`).
- Free tiers may let the provider use prompts to improve its products. The privacy policy says so.
