#!/bin/bash
# Generator template: the project comes from `dotnet new maui`. cwd is the
# (empty) project directory kxbuild created.
#
#   1. dotnet new maui      → the stock MAUI app, ApplicationId = $KXBUILD_BUNDLE_ID
#   2. TargetFrameworks     → only net<major>.0-ios: the stock list also names
#                             android / maccatalyst / windows, whose workloads
#                             are usually not installed (restore fails NETSDK1147)
#   3. dotnet restore       → packages for the editor's C# language service
#                             (no build servers left running with this
#                             script's environment)
#   4. kxbuild doctor       → last, once the project exists: the per-user
#                             MSBuild hooks that let plain `dotnet build` /
#                             `run` / `publish` build and sign for iOS, then a
#                             build-server shutdown so the next build loads
#                             them. Global, idempotent; a failure only warns.
set -euo pipefail

DOTNET=dotnet
if ! command -v "$DOTNET" >/dev/null 2>&1; then
  for d in "/c/Program Files/dotnet" "${PROGRAMFILES:-}/dotnet" "$HOME/.dotnet"; do
    if [ -n "$d" ] && [ -x "$d/dotnet" -o -x "$d/dotnet.exe" ]; then DOTNET="$d/dotnet"; break; fi
  done
fi
if ! command -v "$DOTNET" >/dev/null 2>&1 && [ ! -x "$DOTNET" ] && [ ! -x "$DOTNET.exe" ]; then
  echo "dotnet not found on PATH — install the .NET 11 SDK (https://dotnet.microsoft.com/download) and retry" >&2
  exit 1
fi

VERSION=$("$DOTNET" --version | tr -d '\r')
MAJOR=${VERSION%%.*}
if ! [ "$MAJOR" -ge 11 ] 2>/dev/null; then
  echo ".NET SDK $VERSION found; iOS apps need the .NET 11 SDK or later (https://dotnet.microsoft.com/download) — install it and retry" >&2
  exit 1
fi
if ! "$DOTNET" workload list 2>/dev/null | tr -d '\r' | grep -Eq '^(maui|maui-ios)[[:space:]]'; then
  echo "the .NET MAUI workload for iOS is not installed — run 'dotnet workload install maui-ios' (as administrator when .NET is installed for all users) and retry" >&2
  exit 1
fi
TFM="net${MAJOR}.0-ios"

echo "==> dotnet new maui ($KXBUILD_PROJECT_NAME, $KXBUILD_BUNDLE_ID)"
"$DOTNET" new maui -n "$KXBUILD_PROJECT_NAME" -o . -ap "$KXBUILD_BUNDLE_ID" -f "net${MAJOR}.0" --no-restore

PROJ="$KXBUILD_PROJECT_NAME.csproj"
if [ ! -f "$PROJ" ]; then
  echo "dotnet new maui did not create $PROJ" >&2
  exit 1
fi

echo "==> TargetFrameworks = $TFM"
# The first <TargetFrameworks> becomes the iOS one; the conditional ones that
# append the other platforms are dropped.
sed -i -E \
  -e '/<TargetFrameworks Condition=/d' \
  -e "0,/<TargetFrameworks>[^<]*<\/TargetFrameworks>/s//<TargetFrameworks>$TFM<\/TargetFrameworks>/" \
  "$PROJ"
grep -q "<TargetFrameworks>$TFM</TargetFrameworks>" "$PROJ" || { echo "could not set TargetFrameworks in $PROJ" >&2; exit 1; }
grep -q "<ApplicationId>$KXBUILD_BUNDLE_ID</ApplicationId>" "$PROJ" || \
  sed -i -E "s|<ApplicationId>[^<]*</ApplicationId>|<ApplicationId>$KXBUILD_BUNDLE_ID</ApplicationId>|" "$PROJ"

"$DOTNET" new gitignore >/dev/null 2>&1 || printf 'bin/\nobj/\n' > .gitignore

echo "==> dotnet restore"
if ! "$DOTNET" restore "$PROJ" --disable-build-servers; then
  echo "warning: dotnet restore failed — the first build restores the packages again" >&2
fi

echo "==> kxbuild doctor (.NET for iOS)"
if ! "$KXBUILD_BIN" doctor; then
  echo "warning: kxbuild doctor failed — run 'kxbuild doctor' again before building the iOS app" >&2
fi

# AGENTS.md: how an AI coding agent builds, runs and inspects this project.
sed -e "s/__NAME__/$KXBUILD_PROJECT_NAME/g" -e "s/__BUNDLE_ID__/$KXBUILD_BUNDLE_ID/g" -e "s/__TFM__/$TFM/g" \
  "$KXBUILD_TEMPLATE_DIR/template.files/AGENTS.md" > AGENTS.md
