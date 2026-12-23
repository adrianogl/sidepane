#!/bin/zsh
set -uo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

repo="$(cd "$(dirname "$0")/.." && pwd)"
bundle_id="dev.aglv.sidepane"
min_profile_days="${MIN_PROFILE_DAYS:-3}"
profiles_dir="${PROFILES_DIR:-$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles}"
devices_json="$(mktemp -t sidepane-devices)"
expiring_dir="$(mktemp -d -t sidepane-profiles)"
trap 'rm -rf "$devices_json" "$expiring_dir"' EXIT

log() { print -r -- "[$(date '+%Y-%m-%d %H:%M:%S')] $*" }

notify() {
  osascript -e "display notification \"$1\" with title \"SidePane\"" >/dev/null 2>&1 || true
}

expires_soon() {
  security cms -D -i "$1" 2>/dev/null | python3 -I -c '
import datetime, plistlib, sys
profile = plistlib.loads(sys.stdin.buffer.read())
app_id = profile["Entitlements"].get("application-identifier", "")
now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
remaining = profile["ExpirationDate"] - now
sys.exit(0 if app_id.split(".", 1)[-1] == sys.argv[1] and remaining < datetime.timedelta(days=float(sys.argv[2])) else 1)
' "$bundle_id" "$min_profile_days" 2>/dev/null
}

set_aside_expiring_profiles() {
  local profile
  for profile in "$profiles_dir"/*.mobileprovision(N); do
    expires_soon "$profile" || continue
    log "renovando perfil ${profile:t}"
    mv "$profile" "$expiring_dir/"
  done
}

restore_expiring_profiles() {
  local profile
  for profile in "$expiring_dir"/*.mobileprovision(N); do
    mv "$profile" "$profiles_dir/"
  done
}

cd "$repo" || exit 1

log "gerando projeto"
xcodegen generate --quiet || { log "xcodegen falhou"; notify "Reinstalação falhou no xcodegen"; exit 1; }

xcrun devicectl list devices --json-output "$devices_json" >/dev/null 2>&1
devices=("${(@f)$(python3 -I -c '
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    hardware = d["hardwareProperties"]
    if hardware.get("reality") == "physical" and hardware.get("deviceType") == "iPad" and d["connectionProperties"].get("pairingState") == "paired":
        print(hardware["udid"] + "\t" + d["deviceProperties"]["name"])
' "$devices_json")}")

set_aside_expiring_profiles

failed=()
for entry in "${devices[@]}"; do
  [[ -z "$entry" ]] && continue
  udid="${entry%%$'\t'*}"
  name="${entry#*$'\t'}"
  derived="$repo/build/reinstalar/$udid"
  app="$derived/Build/Products/Release-iphoneos/SidePane.app"
  log "build para $name ($udid)"
  if ! xcodebuild \
    -project SidePane.xcodeproj \
    -scheme SidePane \
    -configuration Release \
    -destination "id=$udid" \
    -derivedDataPath "$derived" \
    -allowProvisioningUpdates \
    -allowProvisioningDeviceRegistration \
    -quiet \
    build; then
    log "build falhou: $name"
    restore_expiring_profiles
    failed+=("$name")
    continue
  fi
  log "instalando em $name"
  if xcrun devicectl device install app --device "$udid" "$app" >/dev/null 2>&1; then
    log "ok: $name"
  else
    log "falhou: $name"
    failed+=("$name")
  fi
done

if (( ${#failed[@]} > 0 )); then
  notify "Não instalou em: ${(j:, :)failed}"
  exit 1
fi

log "concluído"
