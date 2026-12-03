# Solbot iOS shell

A thin native wrapper (Capacitor) around the published web app. The app loads
https://solana-graduation-paper-trading.lovable.app, so every web publish shows up in the app with no rebuild.

The `Build iOS IPA` GitHub Actions workflow builds an **unsigned** `Solbot.ipa` on a macOS runner and uploads it
as a workflow artifact. Sign/sideload it with your usual tool. Run it from the Actions tab or with
`gh workflow run ios-ipa.yml`.
