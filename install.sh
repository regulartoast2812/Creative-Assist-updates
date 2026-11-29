#!/bin/bash
# Creative Assist for the Mac: installs it, or updates it to the newest release. In Terminal:
#
#   curl -fsSL https://raw.githubusercontent.com/regulartoast2812/Creative-Assist-updates/main/install.sh | bash
#
# Running it again updates the app. Your settings and work are kept: they live in ~/Library/Application Support/Creative
# Assist App, not in the app. It goes in ~/Applications (no password needed).
#
# Written in the private Creative Assist repo (distribution/install.sh) and copied into the public updates repo by
# app/tools/release.mjs; app/tests/release.checks.ts checks it.
set -euo pipefail

main() {
  local repo="regulartoast2812/Creative-Assist-updates" arch asset dest app tmp release expected actual
  stop() { printf '\n\033[33m%s\033[0m\n' "$1"; exit 1; }
  step() { printf '  %s\n' "$1"; }

  printf '\n\033[36mCreative Assist\033[0m\n'
  [ "$(uname -s)" = "Darwin" ] || stop "This is the Mac installer. On Windows, use the PowerShell command instead."
  case "$(uname -m)" in
    arm64) arch="arm64" ;;
    x86_64) arch="x64" ;;
    *) stop "Creative Assist doesn't run on this Mac ($(uname -m))." ;;
  esac
  asset="Creative-Assist-mac-$arch.zip"
  dest="${CA_INSTALL_DIR:-$HOME/Applications}"
  app="$dest/Creative Assist.app"

  # Its files can't be replaced while it runs.
  if pgrep -f "$app/Contents/MacOS/" >/dev/null 2>&1; then
    stop "Creative Assist is open. Quit it first (Creative Assist menu, then Quit), then run this again."
  fi

  # A full build made from the source (the developer's own, no edition.json) is never replaced by a release: the
  # install command run by mistake on the developer's Mac would swap it for the Sage + Edie edition.
  if [ -d "$app" ] && [ ! -f "$app/Contents/Resources/app/edition.json" ] && [ -z "${CA_REPLACE_FULL:-}" ]; then
    stop "$app is a full build of Creative Assist made from its source, so it's left as it is. To try a release on this Mac, set CA_INSTALL_DIR to another folder first."
  fi

  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  if [ -n "${CA_INSTALL_FROM:-}" ]; then
    # A release on disk (the checks): the zip and its .sha256 beside it.
    cp "$CA_INSTALL_FROM" "$tmp/$asset"
    expected="$(cut -d' ' -f1 < "$CA_INSTALL_FROM.sha256")"
    release="from $CA_INSTALL_FROM"
  else
    step "Finding the newest release..."
    local list url
    list="$(curl -fsSL -H 'User-Agent: Creative-Assist-installer' "https://api.github.com/repos/$repo/releases?per_page=30")"
    # Newest first; a release made on Windows alone has no Mac zip, so the newest one that has it.
    url="$(printf '%s' "$list" | grep -o "\"browser_download_url\": *\"[^\"]*/$asset\"" | head -1 | sed 's/.*"\(https[^"]*\)"$/\1/')"
    [ -n "$url" ] || stop "There's no release for this Mac yet. Ask whoever sent you this for one."
    release="$(basename "$(dirname "$url")")"
    step "Downloading $release..."
    curl -fL --progress-bar -o "$tmp/$asset" "$url"
    expected="$(curl -fsSL "$url.sha256" | cut -d' ' -f1)"
  fi

  actual="$(shasum -a 256 "$tmp/$asset" | cut -d' ' -f1)"
  [ "$actual" = "$expected" ] || stop "The download didn't match the release (it may have been cut short). Nothing was changed; run this again."

  step "Unpacking..."
  mkdir -p "$tmp/unpacked"
  ditto -x -k "$tmp/$asset" "$tmp/unpacked"
  [ -d "$tmp/unpacked/Creative Assist.app" ] || stop "The release doesn't hold Creative Assist.app. Nothing was changed."
  xattr -dr com.apple.quarantine "$tmp/unpacked/Creative Assist.app" 2>/dev/null || true

  # The old copy is set aside first and put back if the new one can't go in, so a failure never leaves no app.
  mkdir -p "$dest"
  if [ -d "$app" ]; then mv "$app" "$tmp/old.app"; fi
  if ! mv "$tmp/unpacked/Creative Assist.app" "$app"; then
    [ -d "$tmp/old.app" ] && mv "$tmp/old.app" "$app"
    stop "Creative Assist couldn't be put in $dest. Nothing you had was removed."
  fi

  printf '\n\033[32mInstalled %s in %s\033[0m\n' "$release" "$dest"
  printf '  Open it from Applications in your home folder, or Spotlight: Creative Assist. Run the same command again to update it.\n'
  if [ -z "${CA_NO_LAUNCH:-}" ]; then open "$app"; fi
}

main "$@"
