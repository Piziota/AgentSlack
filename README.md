# AgentSlack

AgentSlack is a native SwiftUI iPhone app (iOS 17+) that feels like a Slack workspace for your AI agents. Chat 1-on-1 in Direct Messages, or bring every agent into `#all-agents` and custom group channels.

The project uses only Apple frameworks: SwiftUI, Foundation, Security, and Observation. There are no third-party packages.

## Requirements

- A Mac with **Xcode 15 or later**
- iOS 17+ Simulator, or a physical iPhone running iOS 17+

This repository is an Xcode project. It is not a web app.

## Open and run in Xcode

1. Clone or download this repository.
2. Open `AgentSlack.xcodeproj` in Xcode (double-click the project, or **File → Open**).
3. Select the **AgentSlack** scheme.
4. Choose an iPhone simulator, or plug in your iPhone and select it as the run destination.
5. If you use a physical device, set your Team under **Signing & Capabilities**.
6. Press **Run** (`Cmd + R`).

On first launch the app seeds four starter agents — `@strategist`, `@engineer`, `@designer`, and `@researcher` — plus `#all-agents` and a DM for each agent.

## Try it immediately with Demo Mode

Demo Mode is **on automatically when no API key is saved**. You can send messages, mention agents, run Team Mode, open threads, and watch simulated streaming replies without any network setup.

You can also force Demo Mode in **Settings**.

## Connect a live model

1. Open **Settings** (gear icon).
2. Pick a provider preset:
   - **xAI / Grok**: `https://api.x.ai/v1`
   - **OpenAI**: `https://api.openai.com/v1`
   - **OpenRouter**: `https://openrouter.ai/api/v1`
   - **Custom**: any OpenAI-compatible base URL
3. Paste your API key and tap **Save key to Keychain**.
4. Turn off **Force Demo Mode** if it is enabled.

Keys are stored in the iOS Keychain, not in the workspace JSON file.

Each agent can override the model and base URL. Streaming uses the OpenAI-compatible `POST /chat/completions` Server-Sent Events API.

## How to use the workspace

- **Channels** are group chats. `#all-agents` always includes every agent.
- **Direct Messages** are 1-on-1 chats with a single agent.
- Type `@` in a group composer to mention one or more agents.
- If nobody is mentioned, **Team Mode** decides how the channel replies:
  - **Round-table**: agents answer in turn and see earlier replies from that turn.
  - **All at once**: every channel agent answers concurrently.
- Tap a message to open a **thread**.
- Long-press a message to copy, react, or reply in thread.
- Use the stop button to cancel an in-flight team response.
- Create, edit, duplicate, and delete agents from **Manage agents**.
- Create custom channels and edit name, topic, and members from the channel info button.

Conversations, agents, channels, and settings persist locally across launches.

## Project layout

```
AgentSlack.xcodeproj     Xcode project (open this)
project.yml              Optional XcodeGen spec
AgentSlack/
  Models/                Agents, channels, messages, settings
  Core/                  Mention parser, orchestrator, SSE/API client, Keychain, persistence, Demo Mode
  Store/                 Observable workspace store
  Views/                 Slack-style iPhone UI
  Theme/                 Colors and avatars
AgentSlackTests/         Unit tests for core logic
```

Core logic is kept free of UI code so it can be unit-tested.

## Run tests

In Xcode: **Product → Test** (`Cmd + U`) with the AgentSlack scheme.

The tests cover mention parsing, SSE decoding, group routing, Markdown/code block splitting, Demo Mode collaboration text, and local persistence.

## Optional: regenerate the Xcode project

If you use [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
xcodegen generate
```

The committed `AgentSlack.xcodeproj` is already complete, so XcodeGen is not required.

## Install on an iPhone without a Mac

You can build AgentSlack on GitHub Actions macOS runners, then install it on an iPhone from Windows. This repository does not create a GitHub remote for you. Put the project in a GitHub repository you control, with Actions enabled, before using these workflows.

The workflows were written against the official runner-image and vendor docs current in December 2026:

- GitHub-hosted `macos-26` is the current `macos-latest` image. The image readme dated 2026-12-15 lists Xcode 26.6 as the default, with iPhone 17 simulators on iOS 26.2, 26.4, and 26.5.
- `macos-15` is still available, but its default Xcode is 16.4. App Store Connect has required Xcode 26 and the iOS 26 SDK for uploads since April 28, 2026.
- The unsigned IPA workflow and the TestFlight workflow both run on `macos-26` and select Xcode 26.x explicitly.

macOS runner minutes are billed for private repositories. Public repositories can use standard runners at no charge, subject to GitHub's current Actions terms.

### Route A: unsigned IPA + AltStore, no paid Apple Developer membership

This route needs no GitHub secrets. AltStore signs the app on your Windows PC with a free Apple ID at install time.

1. Push or upload this project to a GitHub repository.
2. Open the repository on GitHub, go to **Actions**, and choose **Build unsigned IPA**.
3. Click **Run workflow**. The job tests on an iOS Simulator, builds a Release `iphoneos` binary with code signing disabled, and uploads `AgentSlack.ipa`.
4. When the run finishes, open the run summary and download the **AgentSlack-unsigned-ipa** artifact. GitHub stores artifacts as zip archives, so the download is a zip. Unzip it and keep `AgentSlack.ipa`. Do not try to install the outer zip on the phone.
5. On Windows 10 or later, install AltStore Classic using AltStore's current Windows guide:
   - Install the latest iTunes from the Microsoft Store. AltStore's Windows guide says iCloud is no longer required.
   - Download AltServer for Windows from [altstore.io](https://altstore.io/), extract `AltInstaller.zip`, and run `Setup.exe`.
   - Start AltServer as administrator and allow private-network access if Windows asks.
   - Connect and unlock the iPhone, trust the computer, open iTunes, sign in with your Apple ID, and enable Wi-Fi sync.
   - Click the AltServer tray icon, choose **Install AltStore**, select the iPhone, and sign in with the Apple ID.
   - On the iPhone, trust that Apple ID under **Settings → General → Profiles & Device Management** (the menu name can vary).
   - On iOS 16 or later, enable **Settings → Privacy & Security → Developer Mode**.
6. Copy `AgentSlack.ipa` to the iPhone, for example with the Files app or iCloud Drive.
7. Open AltStore, go to **My Apps**, tap **+**, and choose `AgentSlack.ipa`. AltStore signs it with your Apple ID and installs it.
8. Keep AltServer running on the same Wi-Fi network, or refresh from AltStore, before the signature expires.

Free Apple ID limits, from Apple and AltStore:

- Apple Personal Team profiles expire 7 days after they are issued. You then have to reinstall or refresh the app.
- Apple allows up to 10 App IDs and 3 devices, and those registrations also expire after 7 days.
- Apple allows up to 3 apps installed per device with a free Personal Team. AltStore itself uses one of those slots, and AltStore documents the same 3-sideloaded-app limit.
- A free Apple ID cannot use TestFlight or App Store Connect.

If AltServer cannot see the iPhone, use AltStore's troubleshooting guide. Older AltStore troubleshooting notes also recommend Apple's desktop iTunes/iCloud installers if a Microsoft Store install conflicts.

### Route B: TestFlight, paid Apple Developer Program

TestFlight requires Apple Developer Program membership. Create the app record in App Store Connect with the same bundle ID you will upload, default `com.agentslack.app`.

This workflow is manual-only. It fails immediately if required secrets are missing, and it never prints secret values.

Repository secrets:

| Secret | What to store |
| --- | --- |
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect API key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID from Users and Access → Integrations → App Store Connect API |
| `APP_STORE_CONNECT_API_KEY` | Contents of the downloaded `.p8` private key, either raw PEM or base64 |
| `APPLE_TEAM_ID` | Optional if you pass the Team ID as a workflow input or repository variable |

Repository variables or workflow inputs:

| Name | Purpose |
| --- | --- |
| `IOS_BUNDLE_ID` or the `bundle_id` input | Bundle identifier. Default `com.agentslack.app`. |
| `APPLE_TEAM_ID` or the `team_id` input | 10-character Apple Developer Team ID. |
| `marketing_version` input | Optional marketing version override. |

Create a **team** App Store Connect API key, not an individual key. Individual keys cannot use provisioning endpoints. Use a role that can manage certificates and profiles; Admin is the reliable choice for cloud signing with `-allowProvisioningUpdates`. Download the `.p8` once and store it only as a GitHub secret.

Then open **Actions → Upload to TestFlight → Run workflow**. The job checks the app icon, bundle ID, and version settings, archives with the API key, increments `CURRENT_PROJECT_VERSION` to the GitHub run number, and uploads to App Store Connect. After Apple finishes processing, add testers in TestFlight.

The API key file is written only to the runner's temporary directory and is deleted at the end of the job.

## Notes

- Minimum deployment target is iOS 17.0.
- Arbitrary loads are enabled so custom or local OpenAI-compatible endpoints can be used during development.
- Linux cannot compile the SwiftUI app target. On a Mac, open the project in Xcode to build and run.
- The GitHub Actions workflows have not been executed on a macOS runner in this environment. Treat the first Actions run as the real compile check.
