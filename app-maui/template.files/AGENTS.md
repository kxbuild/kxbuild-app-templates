# Working on __NAME__ with an AI coding agent

This is a .NET MAUI app for iOS, built with KXBuild on Windows. Build, run and package it with the plain `dotnet` commands below; use kxdevice for the iPhone and kxstore for App Store Connect. kxdevice and kxstore accept `--json`, which turns stdout into one JSON event per line.

## Project facts

- Name: `__NAME__` · bundle identifier: `__BUNDLE_ID__` (`ApplicationId` in `__NAME__.csproj`)
- Target framework: `__TFM__`, device runtime identifier `ios-arm64`
- Pages: `MainPage.xaml` + `MainPage.xaml.cs`; app setup: `MauiProgram.cs`, `App.xaml`, `AppShell.xaml`; iOS-specific code: `Platforms/iOS/`
- Images, fonts and the app icon: `Resources/` (declared in the `.csproj`)

## Build, run, package

- Build for the device: `dotnet build -f __TFM__ -r ios-arm64`
- Build, install and launch on a connected iPhone: `dotnet run -f __TFM__ -r ios-arm64 --device <udid>` (the udid comes from `kxdevice device list --json`)
- Hot reload while you edit C# and XAML: `dotnet watch -f __TFM__ -r ios-arm64 --device <udid>`; it needs the iPhone on a USB cable
- Release .ipa: `dotnet publish -c Release -f __TFM__ -r ios-arm64`; the .ipa is written under `bin/Release/__TFM__/ios-arm64/publish/`
- After `kxbuild doctor` has run once these commands work in any terminal. A build error about iOS tools or signing is fixed by running `kxbuild doctor` again.
- NuGet packages: `dotnet add package <id>`; they are picked up by the next build.

## Signing

- A build or install that fails for a signing reason (no certificate, no provisioning profile, the iPhone is not in the profile) is fixed by `kxbuild setup-signing --bundle-id __BUNDLE_ID__ --json`, then building again. It registers the bundle id and the connected iPhone, reuses or issues a certificate and writes the profile into the KXBuild `keychain` folder.
- It uses the user's App Store Connect API key. Exit code 8 means no key is saved yet: ask the user for the path of their `AuthKey_XXXX.p8` file and its Issuer ID (App Store Connect > Users and Access > Integrations > Team Keys, Admin role; never read or print the file) and run the command once with `--api-key-path <file> --api-issuer-id <id>`. The key is saved for later runs.
- For an App Store build run it with `--export app-store` first. A distribution certificate is only issued when the team has none; otherwise the command says which `.p12` to copy into the keychain folder.
- A user who already has a `.p12` and a `.mobileprovision` can put them in a `keychain/` folder in the project instead, with the certificate password in `password.properties` there (`<file>.p12=<password>`).
- For the App Store build pick the profile with `-p:CodesignProvision="__BUNDLE_ID__ AppStore"` on `dotnet publish`.
- Entitlements go in `Platforms/iOS/Entitlements.plist`, Info.plist keys in `Platforms/iOS/Info.plist`.

## Publish to App Store Connect (only when the user asks)

- kxstore is KXBuild's App Store Connect command line (installed with KXBuild); every command accepts `--json` and `kxstore exit-codes` lists the exit codes. It signs in once with an App Store Connect API key: `kxstore login --api-key-file AuthKey_XXXX.json` (ask the user for the file; never read or print it yourself).
- Upload the Release .ipa: `kxstore build upload <path to the .ipa> --json` (raise `ApplicationVersion` in the `.csproj` first; a build number Apple already has is reported as a conflict). Add `--wait` when the next step needs the processed build.
- Store listing: `kxstore metadata export --dir metadata-bundle --json`, edit the text files per locale, `kxstore metadata import --json`; screenshots: `kxstore screenshot upload --locale en-US <folder> --json`.
- Whole pipeline (version, upload, metadata, screenshots, compliance, review): `kxstore init --bundle-id __BUNDLE_ID__ --name "__NAME__"` once, then `kxstore release --dry-run --json` to see the plan and `kxstore release --no-submit --json` to do everything except App Review; submit only when the user says so (`kxstore review submit --yes --json`).
- `capability_not_supported` means Apple's API cannot do that step (creating the App record, privacy labels, agreements): tell the user what to do in App Store Connect on the web, then rerun. `kxstore skill --install user` installs the full command reference as a skill file.

## Device

- The iPhone is connected over USB and has trusted this computer; `kxdevice device list --json` shows it.
- Logs of the running app: `kxdevice ostrace --pid <pid> --duration 10s --json` (`kxdevice apps ps --json` shows the pid). Screenshot: `kxdevice instruments screenshot -o shot.png --json`. Crash reports: `kxdevice crash list`.
- Debug builds carry KXBuild's UI inspector: `kxdevice ui find`, `kxdevice ui tap` and `kxdevice ui screenshot` read and drive the running app's controls.

## MCP servers

kxbuild and kxdevice are also MCP servers; prefer them over shelling out when your client supports MCP (logs, screenshots, UI taps as tools).

- Claude Code: `claude mcp add kxbuild -- kxbuild mcp` and `claude mcp add kxdevice -- kxdevice mcp`
- Cursor, Windsurf, Codex and others: add `{"mcpServers":{"kxbuild":{"command":"kxbuild","args":["mcp"]},"kxdevice":{"command":"kxdevice","args":["mcp"]}}}` to the client's MCP configuration
- VS Code with the KXBuild extension registers both automatically
