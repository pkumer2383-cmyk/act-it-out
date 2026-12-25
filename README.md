# Act It Out: Reverse Charades

Reverse charades for two people on one iPhone. One player directs from a cue card
with a secret word and three stage directions; the other acts them out and guesses.
Also a timed lightning round. 160 cards in five decks.

- Bundle ID `app.forge.actitout`, display name **Act It Out**, iPhone only, portrait,
  iOS 15 or later. Flutter 3.44.6 (the same as Between Us).
- **Local only.** No account, no server, no network calls, no ads, no tracking.
  Names, settings and played cards live in `shared_preferences` (UserDefaults) on
  the phone. `ITSAppUsesNonExemptEncryption` is false.
- Signing and upload copy the Between Us pipeline, which already ships to TestFlight.

## What's here

| Path | What it is |
| --- | --- |
| `lib/core/game.dart` | The rules: classic scoring (3/2/1/0), roles that swap every card, the lightning round, fresh cards first. Pure Dart. |
| `lib/core/settings.dart` | What the app remembers and how it is saved on the phone. |
| `lib/ui/` | The screens: setup (Play tab), All cards, the game (hand-off, card, timer, pause, winner), About. `theme.dart` holds the curtain-red look. |
| `content/decks.txt` | Every card, in plain text. Edit cards here. |
| `tool/build_decks.mjs` | Checks the cards (three directions, no direction gives the word away, wording fit for a young audience) and writes `lib/data/decks.dart`. `--check` only checks. |
| `tool/make_icons.py` | Draws the icon and launch image in every size Xcode needs (Python + Pillow). |
| `tool/screens/screens_test.dart` + `tool/frame_screens.py` | Render the five App Store screenshots with the real fonts, then add captions. Output in `store/screenshots/`. |
| `app_store_assets/metadata/en-US/` | The App Store listing text, ready to paste. |
| `docs/` | The public support, privacy and home pages (GitHub Pages serves this folder). |
| `.github/workflows/ci.yml` | Format, card check, analyze, tests, release-script tests. Ubuntu. |
| `.github/workflows/ios-testflight.yml` | Manual only. Builds the signed IPA on macOS and, if ticked, uploads it to App Store Connect and adds it to "Act It Out Internal Testers". |
| `.github/scripts/app_store_connect_release.py` | The Between Us TestFlight finisher with this bundle ID. |

## Everyday commands

```
flutter test                                   # 25 tests
node tool/build_decks.mjs                      # after editing content/decks.txt
flutter test tool/screens/screens_test.dart --update-goldens && python3 tool/frame_screens.py
python3 tool/make_icons.py
python3 -m unittest discover -s .github/scripts/tests
```

## Cost

Builds run on GitHub Actions. Standard GitHub-hosted runners, macOS included, are
free and unlimited for **public** repositories, so this repo is meant to be public:
the code holds no secrets (signing keys live in GitHub Secrets, which forks and pull
requests from forks can't read, and the build workflow only runs when the owner
starts it). A private repo would spend the account's monthly minutes, macOS at 10x.
Backup if GitHub ever fails: Codemagic's free plan (500 macOS minutes a month).

## One-time setup (Patrick's steps)

Apple and GitHub account steps, so they're yours. Roughly 20 minutes.

1. **App ID.** developer.apple.com > Certificates, Identifiers & Profiles > Identifiers > +
   > App IDs > App. Description `Act It Out`, Bundle ID (explicit) `app.forge.actitout`.
   No capabilities.
2. **Profile.** Profiles > + > Distribution > App Store Connect. Pick `app.forge.actitout`
   and the Apple Distribution certificate Between Us uses. Name it exactly
   **`Act It Out App Store`** (the Xcode project looks for that name). Download it.
3. **App record.** App Store Connect > Apps > + > New App. iOS, name
   **Act It Out: Reverse Charades** (if taken: Cue Card: Reverse Charades), language
   English (U.S.), bundle ID `app.forge.actitout`, SKU `act-it-out-ios`, Full Access.
4. **Repo.** A new **public** repo `act-it-out` with this folder as its first commit
   (Claude Code can do it on your yes). Then Settings > Pages > Deploy from branch
   `main`, folder `/docs`, so the support and privacy pages go live at
   `https://pkumer2383-cmyk.github.io/act-it-out/`.
5. **Secrets.** Settings > Secrets and variables > Actions. Six are the same values as
   the Between Us repo (`APPLE_TEAM_ID`, `IOS_DISTRIBUTION_P12_BASE64`,
   `IOS_DISTRIBUTION_P12_PASSWORD`, `APP_STORE_CONNECT_API_KEY_ID`,
   `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_BASE64`); GitHub never
   shows saved secrets again, so use the original files. The seventh,
   `IOS_PROVISIONING_PROFILE_BASE64`, is the new profile. In PowerShell:
   ```
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Downloads\Act_It_Out_App_Store.mobileprovision")) | Set-Clipboard
   ```

## Ship a build

1. Push to `main` and wait for **Act It Out CI** to pass.
2. Actions > **Act It Out iOS build (TestFlight and App Store)** > Run workflow on
   `main`, tick **Upload the built IPA to TestFlight**.
3. About 10 to 30 minutes later the build shows in App Store Connect and in TestFlight
   under Act It Out Internal Testers. Install it from TestFlight and play a game.

Each run's build number is the workflow run number, so builds never collide.

## Put it on the App Store

The listing, privacy answers, age rating answers and review steps are in the
**Act It Out App Store playbook** in Drive and in `app_store_assets/`. In short: fill
the listing, upload the five screenshots from `store/screenshots/`, answer App Privacy
with **Data Not Collected**, answer the age rating questions, pick the build, then
Add for Review > Submit. Apple usually answers within a day or two.
