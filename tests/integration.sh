#!/bin/bash
# Integration test: install and run the built package the way FygoOS does,
# then check the socket, the localhost port, External access and that the desktop
# entry stays the packaged one. Used by the release workflow; also runs in WSL.
#   tests/integration.sh [package.fpk]
set -u
APP=cleanuparr PREFIX=/app/cleanuparr PORT=21011 SHARE=Cleanuparr OK="200"
PKG="${1:-dist/cleanuparr.fpk}"
W="$(mktemp -d)"
fails=0

check() { # name, expected (regex), actual
  if [[ "$3" =~ ^($2)$ ]]; then echo "ok   $1 ($3)"; else echo "FAIL $1: got '$3', want '$2'"; fails=$((fails + 1)); fi
}
code() { curl -s -m 5 -o /dev/null -w '%{http_code}' "$@"; }
sock() { code --unix-socket "$W/app/app.sock" "$@"; }
dump() { echo "--- error file"; cat "$W/err" 2>/dev/null; echo "--- logs"; tail -n 30 "$W"/var/*.log "$W"/var/*.out 2>/dev/null; }
cleanup() { bash "$W/pkg/cmd/main" stop >/dev/null 2>&1; rm -rf "$W"; }
trap cleanup EXIT

mkdir -p "$W/pkg" "$W/app" "$W/var"
tar -xzf "$PKG" -C "$W/pkg" && tar -xzf "$W/pkg/app.tgz" -C "$W/app" || { echo "FAIL cannot extract $PKG"; exit 1; }
cp "$W/app/ui/config" "$W/entry"
export TRIM_APPDEST="$W/app" TRIM_PKGVAR="$W/var" TRIM_TEMP_LOGFILE="$W/err" TRIM_APPNAME="$APP"
if [ -n "$SHARE" ]; then
  mkdir -p "$W/share/$SHARE"
  export TRIM_DATA_SHARE_PATHS="$W/share/$SHARE"
fi
lan="$(hostname -I | awk '{print $1}')"
cmd() { bash "$W/pkg/cmd/$1" "${@:2}" >/dev/null 2>&1; echo $?; }
same() { cmp -s "$1" "$2" && echo same || echo different; }

check "no CRLF in cmd/*" 0 "$(grep -l $'\r' "$W"/pkg/cmd/* | wc -l)"
check "cmd/main is executable" yes "$([ -x "$W/pkg/cmd/main" ] && echo yes || echo no)"

check install_callback 0 "$(wizard_port=$PORT wizard_port_access=false cmd install_callback)"
r="$(cmd main start)"; check start 0 "$r"; [ "$r" = 0 ] || dump
check status 0 "$(cmd main status)"
sleep 2
check "socket answers" "$OK" "$(sock "http://x$PREFIX/")"
check "localhost port answers" "$OK" "$(code "http://127.0.0.1:$PORT$PREFIX/")"
check "LAN blocked" 000 "$(code "http://$lan:$PORT$PREFIX/")"
check "CSP header" 1 "$(curl -s -m 5 -o /dev/null -D - -H 'Accept: text/html' --unix-socket "$W/app/app.sock" "http://x$PREFIX/" | grep -ci '^content-security-policy:')"
check "desktop entry is a window" 1 "$(grep -c '"type": "iframe"' "$W/app/ui/config")"

# wizard_open_mode: a choice of the versions up to 2.11.5-2, now ignored.
check "External access on" 0 "$(wizard_port=$PORT wizard_port_access=true wizard_open_mode=tab cmd config_callback)"
sleep 6
check "LAN open" "$OK" "$(code "http://$lan:$PORT$PREFIX/")"
check "External access on: desktop entry unchanged" same "$(same "$W/entry" "$W/app/ui/config")"
check "no open_mode in the settings" 0 "$(grep -c '^open_mode=' "$W/var/settings")"

check "External access off" 0 "$(wizard_port=$PORT wizard_port_access=false wizard_open_mode=tab cmd config_callback)"
sleep 6
check "LAN closed again" 000 "$(code "http://$lan:$PORT$PREFIX/")"
check "External access off: desktop entry unchanged" same "$(same "$W/entry" "$W/app/ui/config")"

check "port 80 refused" 1 "$(wizard_port=80 cmd config_callback)"
echo keep > "$W/target"
mv "$W/var/settings" "$W/settings.bak" && ln -s "$W/target" "$W/var/settings"
check "symlinked settings refused" 1 "$(wizard_port=$PORT cmd config_callback)"
check "symlink target untouched" keep "$(cat "$W/target")"
rm -f "$W/var/settings" && mv "$W/settings.bak" "$W/var/settings"

check stop 0 "$(cmd main stop)"
check "status after stop" 3 "$(cmd main status)"
check "socket removed" no "$([ -e "$W/app/app.sock" ] && echo yes || echo no)"

# Update from a version that had the browser tab, with the tab saved.
printf 'port_access=true\nport=%s\nopen_mode=tab\n' "$PORT" > "$W/var/settings"
cp "$W/var/settings" "$W/settings.old"
# FygoOS runs install_callback too, before upgrade_callback, without showing the form.
upgrade() { # name, [VAR=value...]: form values that FygoOS may give
  check "$1: install_callback, upgrade_callback" "0 0" "$(export TRIM_APP_STATUS=UPGRADE "${@:2}"; echo "$(cmd install_callback) $(cmd upgrade_callback)")"
  check "$1: settings unchanged" same "$(same "$W/settings.old" "$W/var/settings")"
}
upgrade "upgrade"
upgrade "upgrade, other form values" wizard_port=11011 wizard_port_access=false
check "upgrade: desktop entry unchanged" same "$(same "$W/entry" "$W/app/ui/config")"
# The next save drops the old line. The form has no port here: the saved one is kept.
check "save after the upgrade" 0 "$(wizard_port_access=true cmd config_callback)"
check "save after the upgrade: open_mode dropped, port and External access kept" "port_access=true port=$PORT" "$(paste -sd' ' "$W/var/settings")"

if [ "$fails" -eq 0 ]; then echo "All checks passed."; else echo "$fails check(s) failed."; exit 1; fi
