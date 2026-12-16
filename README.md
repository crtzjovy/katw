# Nector for iPhone

The iPhone version of your Nector PC app. You do not need a Mac: GitHub builds the app for you.

## 1. Put it on GitHub
1. Make a free account at github.com and create a **New repository** (name: `nector-iphone`, Private is fine).
2. Unzip this folder on your PC. Open the repository page, press **Add file > Upload files**, and drag in
   **everything inside the unzipped folder** (`App`, `Data`, `project.yml`, `.gitignore` and the hidden `.github` folder).
3. Press **Commit changes**.
4. Check that the file `.github/workflows/build.yml` is in the repository. If the hidden folder did not upload, press
   **Add file > Create new file**, type the name `.github/workflows/build.yml`, paste the contents of that file from this zip, and commit.

## 2. Let GitHub build the app
1. Open the **Actions** tab. The build starts by itself after your upload (or press **Build iPhone app > Run workflow**).
2. Wait about 5 to 10 minutes until it shows a green tick.
3. Open the finished run and download **Nector-ipa** at the bottom (a zip that holds `Nector.ipa`).
4. If the run is red, open it, copy the red error lines and send them to Claude. It is a normal first-build fix.

## 3. Install on your iPhone (no Mac)
The app file is unsigned, so a signing tool puts your free Apple ID on it:
1. On your PC install **Sideloadly** (sideloadly.io) or **AltStore** (altstore.io).
2. Connect the iPhone with a cable, open Sideloadly, drag `Nector.ipa` in, enter your Apple ID and press Start.
3. On the iPhone: Settings > General > VPN & Device Management > trust your Apple ID.
4. iOS 16 or newer: Settings > Privacy & Security > **Developer Mode** > On (the phone restarts).
A free Apple ID installs last 7 days; run Sideloadly again to renew (AltStore can renew by itself).

## 4. First use
1. Create an account (stored only on your iPhone).
2. **Profile > Keys**: paste your Twelve Data key (live readings) and your Anthropic key (chat and chart pictures).
3. Signals tab: type `EUR/USD`, `gold`, or `scan`.

## What is in the app
- Learn: 56 illustrated lessons and 15 practical lessons, with progress.
- Quiz: 79 questions, best score.
- Calculator: pip value, profit, margin, position size.
- Trade: the practice terminal with virtual money.
- Signals: the bot with the seven checks, scan of the 7 majors with the 5-minute trend check, free chat, and chart screenshots.
- Olymp Trade: the Olymp Trade web platform, an Analyze button that reads the chart picture, Won / Lost and History.
- Profile: progress, keys, log out, delete account.

## Different from the PC app
- Accounts and history live on the phone, not in MySQL (so nothing is shared with the PC).
- No automatic GET READY / ENTER NOW timer and no Telegram alerts.
- Education only, not financial advice. Nector never places trades.
