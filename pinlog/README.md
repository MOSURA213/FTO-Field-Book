# Pinlog

Injection tracker for iPhone, with Home Screen and Lock Screen widgets.

- **Today tab:** one card per compound with a live countdown to the next dose, a progress bar for the current interval, and a Log button (you can change the amount, time and note).
- **Levels tab:** an estimated curve for each compound, built from your logged doses and the half-life you enter. A dashed line shows where it goes if you stay on schedule.
- **History tab:** every logged dose by day. Swipe left to delete one you logged by mistake.
- **Widgets:**
  - "Next dose" (small, plus Lock Screen circle, rectangle and inline). Long-press it and choose Edit Widget to pin it to one compound, or leave it empty to show whichever is due next. The small one has a one-tap Log button.
  - "All compounds" (medium and large). Lists everything, soonest due first, each with its own + button.
- **Siri and Shortcuts:** "Log a dose in Pinlog".

Everything stays on your phone in one file. There is no account and no server.

---

## Getting it onto your phone (no Mac needed)

### 1. App Store Connect: create the app record
1. Go to appstoreconnect.apple.com, open **Apps**, tap **+**, then **New App**.
2. Platform: iOS. Name: **Pinlog**. If that name is taken, any name works, since this only sets the store name.
3. Bundle ID: pick **com.mosurabeats.pinlog**. If it isn't in the list, do step 1b first.
4. SKU: anything, for example `pinlog`.

**1b. Only if the bundle ID wasn't listed:** go to developer.apple.com, open **Certificates, IDs & Profiles**, then **Identifiers**.
- Create an **App Group** `group.com.mosurabeats.pinlog`.
- Create an **App ID** `com.mosurabeats.pinlog`, turn on **App Groups**, and assign it the group.
- Create an **App ID** `com.mosurabeats.pinlog.widget`, turn on **App Groups**, and assign it the same group.

### 2. GitHub: create the repo
1. Create a new **private** repo, for example `Pinlog`.
2. Upload everything in this folder, **including the `.github` folder**. It holds the build instructions, and some computers hide folders that start with a dot.

### 3. Add your keys as repo secrets
In the repo, open **Settings**, then **Secrets and variables**, then **Actions**, then **New repository secret**. Add the same four values FieldBook uses, with the same names:

| Secret | What goes in it |
|---|---|
| `ASC_KEY_ID` | App Store Connect API key ID |
| `ASC_ISSUER_ID` | Issuer ID |
| `ASC_PRIVATE_KEY` | The full text of the `.p8` key file |
| `APPLE_TEAM_ID` | Team ID (`75UY8KLQTA`) |

### 4. Build
Every push compiles the app as a check. To send a build to TestFlight, open **Actions**, choose **iOS build and TestFlight**, then tap **Run workflow**. You can also put `[testflight]` in a commit message. After the build, Apple takes a few minutes to process it before it shows up in TestFlight.

### 5. Add the widgets
Long-press your Home Screen, tap **Edit**, then **Add Widget**, and search for **Pinlog**. For the Lock Screen, long-press it, tap **Customize**, then **Lock Screen**, and tap the widget row.

---

## If the build fails
- **Mentions "App Group" or "provisioning profile":** do step 1b by hand, then run the build again.
- **"No suitable application records were found":** the App Store Connect record from step 1 is missing, or its bundle ID doesn't match.
- **Anything else:** copy the red error lines from the failed step and send them to Claude.

## About the level estimate
The curve treats each dose as fully in your system the moment you take it, and then halves it every half-life. Real esters and peptides absorb over hours to days, so actual peaks come later and lower than the chart shows. Use the chart to see your schedule and trends, and use bloodwork for the real numbers.
