#!/bin/bash
# Test of package/cmd without a built package: start, stop and uninstall with
# fake Cleanuparr and gateway programs. Needs perl and ss. Not as root.
#   bash tests/scripts.sh [folder of the scripts]
# Runs copies of the scripts in a temporary folder. In these copies only:
# another internal port, and /vol* and /var/apps moved into that folder, so
# nothing outside it can be deleted.
set -u
[ "$(id -u)" -ne 0 ] || { echo "FAIL do not run as root"; exit 1; }
SRC="$(cd "${1:-$(dirname "$0")/../package/cmd}" && pwd)" || exit 1
W="$(mktemp -d)"; [ -n "$W" ] && [ -d "$W" ] || { echo "FAIL no temporary folder"; exit 1; }
W="$(readlink -f "$W")"
U="${W:?}/root" V="${W:?}/run"
fails=0

check() { # name, expected, actual
  if [ "$2" = "$3" ]; then echo "ok   $1 ($3)"; else echo "FAIL $1: got '$3', want '$2'"; fails=$((fails + 1)); fi
}
cleanup() { # only processes started from $W
  local p
  for p in /proc/[0-9]*; do
    case "$(readlink "$p/exe" 2>/dev/null)" in "$W"/*) kill -KILL "${p#/proc/}" 2>/dev/null ;; esac
  done
  rm -rf "${W:?}"
}
trap cleanup EXIT
free_port() {
  local p="$1"
  while ss -Hltn "( sport = :$p )" | grep -q .; do p=$((p + 1)); done
  echo "$p"
}
PORT="$(free_port 42141)" GWPORT="$(free_port 43141)"

mkdir -p "$W/cmd" "$W/bin"
cp "$SRC"/* "$W/cmd/"
sed -i 's/\r$//' "$W"/cmd/* # a Windows checkout
sed -i -e "s/^CLEANUPARR_PORT=.*/CLEANUPARR_PORT=$PORT/" \
  -e "s#/var/apps/#$U/var/apps/#g" -e "s#\^/vol#^$U/vol#g" "$W/cmd/common" "$W/cmd/uninstall_callback"
check "the copies are redirected" "2 1" "$(grep -c "\^$U/vol" "$W/cmd/uninstall_callback") $(grep -c "^CLEANUPARR_PORT=$PORT" "$W/cmd/common")"
[ "$fails" -eq 0 ] || exit 1

# ---- Start and stop ----------------------------------------------------------
# A fake program copies perl over itself, then runs it: /proc/<pid>/exe is then
# the path of the real program. sleep is 20 times faster, for the scripts only.
printf '#!/bin/bash\necho x >> "$SLEEPS"\nexec /bin/sleep 0.05\n' > "$W/bin/sleep"
cat > "$W/fake.pl" <<'PL'
use IO::Socket::INET; use IO::Socket::UNIX; $| = 1;
my ($what, @a) = @ARGV; my $mode = $ENV{"FAKE_$what"} // ''; print "launched $what $mode\n";
exit 1 if $mode eq 'die';
$SIG{TERM} = sub { select undef, undef, undef, $ENV{FAKE_STOP}; exit 0 } if $ENV{FAKE_STOP} && $what eq 'cleanuparr';
while ($mode eq 'slow') { select undef, undef, undef, 0.1 }
my $s = $what eq 'gateway' ? do { my %o = @a[0..5]; IO::Socket::UNIX->new(Local => $o{-socket}, Listen => 5) }
  : IO::Socket::INET->new(LocalAddr => $ENV{BIND_ADDRESS}, LocalPort => $ENV{PORT}, Listen => 5, ReuseAddr => 1);
$s or die "listen: $!";
$SIG{TERM} = sub { my %o = @a[0..5]; unlink $o{-socket}; exit 0 } if $what eq 'gateway';
while (1) { my $c = $s->accept or next; close $c }
PL
chmod 755 "$W/bin/sleep"
CBIN="$V/app/cleanuparr-$(TRIM_PKGVAR= . "$W/cmd/common"; arch)/bin/Cleanuparr" GBIN="$V/app/bin/gateway-$(TRIM_PKGVAR= . "$W/cmd/common"; arch)"
fake() { # name, path: install a new program there, as an update does
  printf '#!/bin/bash\ncp "%s" "$0.new" && chmod 755 "$0.new" && mv -f "$0.new" "$0" && exec "$0" "%s" %s "$@"\n' \
    "$(readlink -f "$(command -v perl)")" "$W/fake.pl" "$1" > "$2.n"
  chmod 755 "$2.n" && mv -f "$2.n" "$2"
}
run() { # script, arguments: exit code
  env PATH="$W/bin:$PATH" SLEEPS="$W/sleeps" TRIM_APPDEST="$V/app" TRIM_PKGVAR="$V/var" TRIM_TEMP_LOGFILE="$V/err" \
    TRIM_APPNAME=cleanuparr TRIM_DATA_SHARE_PATHS="$V/share/Cleanuparr" bash "$W/cmd/$1" "${@:2}" >/dev/null 2>&1
  echo $?
}
fresh() {
  rm -rf "${W:?}/run"
  mkdir -p "${CBIN%/*}" "${GBIN%/*}" "$V/var" "$V/share/Cleanuparr"
  fake cleanuparr "$CBIN"; fake gateway "$GBIN"
  wizard_port="$GWPORT" run install_callback >/dev/null
}
saved() { sed -n "s/^$1=//p" "$V/var/settings"; }
pid() { cat "$V/var/$1.pid" 2>/dev/null; }
alive() { local p o=""; for p in "$@"; do kill -0 "$p" 2>/dev/null && o+=1 || o+=0; done; echo "$o"; }
ours() { # number of our fake programs running
  local p n=0
  for p in /proc/[0-9]*; do case "$(readlink "$p/exe" 2>/dev/null)" in "$V"/*) n=$((n + 1)) ;; esac; done
  echo "$n"
}

fresh
check "start" 0 "$(run main start)"
check "status" 0 "$(run main status)"
c="$(pid cleanuparr)" g="$(pid gateway)"
check "start again" 0 "$(run main start)"
check "healthy: not restarted" "$c $g" "$(pid cleanuparr) $(pid gateway)"
check "port missing from the form" 0 "$(run config_callback)"
check "saved port kept" "$GWPORT" "$(sed -n 's/^port=//p' "$V/var/settings")"
check "External access on, then off with the switch missing from the form" "0 true 0 false" \
  "$(wizard_port_access=true run config_callback) $(saved port_access) $(run config_callback) $(saved port_access)"
check "stop" 0 "$(run main stop)"
check "both stopped, status" "00 3" "$(alive "$c" "$g") $(run main status)"

# Upgrade: FygoOS runs install_callback, then upgrade_callback, without showing the
# form. The settings written by 2.11.5-2 (three lines) must not change by a byte.
upgrade() { # port_access, port, [VAR=value...]: form values that FygoOS may give
  printf 'port_access=%s\nport=%s\nopen_mode=window\n' "$1" "$2" > "$V/var/settings"
  cp "$V/var/settings" "$V/settings.old"
  (export TRIM_APP_STATUS=UPGRADE "${@:3}"; echo "$(run install_callback) $(run upgrade_callback)")
  cmp -s "$V/settings.old" "$V/var/settings" && echo same || echo different
}
fresh
check "upgrade, default settings" "0 0 same" "$(upgrade false "$GWPORT" | xargs)"
check "upgrade, External access on" "0 0 same" "$(upgrade true "$GWPORT" | xargs)"
check "upgrade, External access on, other form values" "0 0 same" "$(upgrade true "$GWPORT" wizard_port=11011 wizard_port_access=false | xargs)"
perl -MIO::Socket::INET -e 'my $s = IO::Socket::INET->new(LocalAddr => "127.0.0.1", LocalPort => $ARGV[0], Listen => 1) or die; $| = 1; print "x\n"; sleep 60' "$GWPORT" > "$W/held" & holder=$!
until [ -s "$W/held" ] || ! kill -0 "$holder" 2>/dev/null; do /bin/sleep 0.02; done
check "upgrade, port held by another program" "0 0 same" "$(upgrade true "$GWPORT" | xargs)"
kill "$holder"; wait "$holder" 2>/dev/null
check "first save after an upgrade: the old line is gone" "0 port_access=true port=$GWPORT" \
  "$(wizard_port="$GWPORT" wizard_port_access=true run config_callback) $(xargs < "$V/var/settings")"
rm "$V/var/settings"
check "upgrade without settings: written" "0 port_access=false port=$GWPORT" \
  "$(TRIM_APP_STATUS=UPGRADE wizard_port="$GWPORT" run install_callback) $(xargs < "$V/var/settings")"

fresh
check "slow start" 0 "$(FAKE_cleanuparr=slow run main start)"
check "slow start: both run" "0 2" "$(run main status) $(ours)"
check "slow start: stop" "0 0" "$(run main stop) $(ours)"

# stop while start waits: Cleanuparr stops more slowly than start gives up.
fresh; : > "$W/sleeps"
FAKE_cleanuparr=slow FAKE_STOP=1 run main start > "$W/start.code" & job=$!
until [ "$(wc -l < "$W/sleeps")" -ge 57 ] || ! kill -0 "$job" 2>/dev/null; do /bin/sleep 0.02; done
check "stop during a slow start" 0 "$(run main stop)"
wait "$job"
check "stop during a slow start: nothing left" "0 3" "$(ours) $(run main status)"

fresh
check "Cleanuparr dies: start fails" 1 "$(FAKE_cleanuparr=die run main start)"
check "Cleanuparr dies: message, no gateway" "1 0" "$(grep -c "$V/var/cleanuparr.out" "$V/err") $(ours)"
check "Cleanuparr dies: its output is kept" 1 "$(grep -c 'launched cleanuparr die' "$V/var/cleanuparr.out")"
mv "${CBIN%/*}" "$V/gone"
check "binary folder missing: start fails" 1 "$(run main start)"
check "binary folder missing: the file named in the message says why" 1 "$(grep -c "${CBIN%/*}" "$V/var/cleanuparr.out")"
check "previous output kept" 1 "$(grep -c 'launched cleanuparr die' "$V/var/cleanuparr.out.1")"

fresh
perl -MIO::Socket::UNIX -e 'IO::Socket::UNIX->new(Local => $ARGV[0], Listen => 1) or die' "$V/app/app.sock"
check "stale socket present" yes "$([ -S "$V/app/app.sock" ] && echo yes)"
check "stale socket, gateway dies: start fails" 1 "$(FAKE_gateway=die run main start)"
check "stale socket: message" 1 "$(grep -c 'gateway.log' "$V/err")"
run main stop >/dev/null

for how in replaced moved; do
  fresh; run main start >/dev/null
  c="$(pid cleanuparr)" g="$(pid gateway)"
  if [ "$how" = moved ]; then mv "$V/app" "$V/app.old"; mkdir -p "${CBIN%/*}" "${GBIN%/*}"; fi
  fake cleanuparr "$CBIN"; fake gateway "$GBIN"
  check "binaries $how: status" 0 "$(run main status)"
  check "binaries $how: start" 0 "$(run main start)"
  check "binaries $how: old ones stopped, new ones run" "00 $CBIN $GBIN" \
    "$(alive "$c" "$g") $(readlink "/proc/$(pid cleanuparr)/exe") $(readlink "/proc/$(pid gateway)/exe")"
  fake cleanuparr "$CBIN"; fake gateway "$GBIN"
  check "binaries $how: stop" "0 0" "$(run main stop) $(ours)"
done

# ---- Where the data is -------------------------------------------------------
where() { TRIM_PKGVAR="$V/var" TRIM_DATA_SHARE_PATHS="$1" TRIM_APPNAME=cleanuparr bash -c '. "$1"; data_dir' _ "$W/cmd/common"; }
fresh; s="$V/share/Cleanuparr"
check "data: share" "$s" "$(where "$s")"
check "data: share with a final slash" "$s" "$(where "$s/")"
check "data: no share" "$V/var" "$(where "$V/none")"
touch "$V/var/cleanuparr.db"
check "data: database in TRIM_PKGVAR, empty share" "$V/var" "$(where "$s/")"
touch "$s/film-user.mkv"
check "data: database in TRIM_PKGVAR, only a user's file in the share" "$V/var" "$(where "$s")"
for f in cleanuparr.json jwt-key.bin cleanuparr.db; do
  touch "$s/$f"
  check "data: old database in TRIM_PKGVAR, $f in the share" "$s $s" "$(where "$s") $(where "$s/")"
  mv "$s/$f" "$V/"
done

# ---- Uninstall ---------------------------------------------------------------
# $U stands for /.
UVAR="$U/vol1/@appdata/cleanuparr" USHARE="$U/vol1/@appshare/Cleanuparr" LINKS="$U/var/apps/cleanuparr"
data_files() { # Cleanuparr's files in folder $1
  local f
  for f in cleanuparr.db events.db users.db; do touch "$1/$f" "$1/$f-wal" "$1/$f-shm" "$1/$f-journal"; done
  touch "$1/jwt-key.bin" "$1/plex-client-id.txt" "$1/cleanuparr.json"
  mkdir -p "$1/DataProtection-Keys" "$1/logs"; touch "$1/DataProtection-Keys/key.xml" "$1/logs/cleanuparr-1.txt"
}
setup() { # [nolink]: without the links of /var/apps
  rm -rf "${W:?}/root"
  mkdir -p "$UVAR" "$USHARE" "$LINKS/shares" "$U/vol1/Movies"
  touch "$U/vol1/Movies/film.mkv"
  echo port_access=false > "$UVAR/settings"
  touch "$UVAR"/{cleanuparr.pid,gateway.pid,gateway.log,cleanuparr.out,cleanuparr.out.1,settings.Ab12Cd}
  data_files "$USHARE"
  [ "${1:-}" = nolink ] || { ln -s "$UVAR" "$LINKS/var"; ln -s "$USHARE" "$LINKS/shares/Cleanuparr"; }
}
uninstall() { # choice, TRIM_PKGVAR, share paths: exit code and number of messages
  : > "$U/err"
  env wizard_delete_data="$1" TRIM_PKGVAR="$2" TRIM_DATA_SHARE_PATHS="$3" TRIM_APPNAME=cleanuparr \
    TRIM_TEMP_LOGFILE="$U/err" bash "$W/cmd/uninstall_callback" >/dev/null 2>&1
  echo "$? $(wc -l < "$U/err")"
}
n() { find "$1" -mindepth 1 | wc -l; } # $UVAR: 7 entries, $USHARE: 19
left() { echo "$(n "$UVAR") $(n "$USHARE") $(n "$U/vol1/Movies")"; }

for choice in false "" yes; do
  setup
  check "keep ('$choice')" "0 0, 7 19 1" "$(uninstall "$choice" "$UVAR" "$USHARE"), $(left)"
done
setup
check "delete" "0 0, 0 0 1" "$(uninstall true "$UVAR" "$USHARE"), $(left)"
setup
check "delete, share with a final slash" "0 0, 0 0 1" "$(uninstall true "$UVAR" "$USHARE/"), $(left)"
setup
check "delete, through symlinks" "0 0, 0 0 1" "$(uninstall true "$LINKS/var" "$LINKS/shares/Cleanuparr"), $(left)"
setup; mkdir "$USHARE/mine"; touch "$USHARE/film-user.mkv" "$USHARE/mine/a" "$USHARE/cleanuparr.db.bak" "$UVAR/other"
check "delete, the user's files are kept" "0 2, 1 4 1" "$(uninstall true "$UVAR" "$USHARE"), $(left)"
check "delete, the message names them" 1 "$(grep -c "Left in $USHARE: cleanuparr.db.bak, film-user.mkv, mine\." "$U/err")"
setup; mv "$USHARE/logs" "$U/oldlogs"; ln -s "$U/vol1/Movies" "$USHARE/logs"
mv "$USHARE/events.db" "$U/vol1/my-events.db"; ln -s "$U/vol1/my-events.db" "$USHARE/events.db"
check "delete, logs and a database are links" "0 2, 0 0 1" "$(uninstall true "$UVAR" "$USHARE"), $(left)"
check "delete, links: the targets are kept and named" "yes 1 1" \
  "$([ -f "$U/vol1/my-events.db" ] && echo yes) $(grep -c "left in place: $U/vol1/Movies\." "$U/err") $(grep -c "left in place: $U/vol1/my-events.db\." "$U/err")"
setup; mkdir "$U/links"; ln -s "$U/vol1/Movies" "$U/links/Cleanuparr"
check "delete, share links to a movie folder" "0 1, 0 19 1" "$(uninstall true "$UVAR" "$U/links/Cleanuparr"), $(left)"
setup; mkdir "$U/vol1/Cleanuparr"; touch "$U/vol1/Cleanuparr/photo.jpg"
check "delete, foreign folder of the same name" "0 1, 0 19 1" "$(uninstall true "$UVAR" "$U/vol1/Cleanuparr"), $(left)"
check "foreign folder kept" 1 "$(n "$U/vol1/Cleanuparr")"
setup; mkdir "$U/vol1/Cleanuparr"; touch "$U/vol1/Cleanuparr/photo.jpg" "$U/vol1/Cleanuparr/cleanuparr.db"
check "delete, foreign folder with a database" "0 1" "$(uninstall true "$UVAR" "$U/vol1/Cleanuparr")"
check "its photo is kept" yes "$([ -f "$U/vol1/Cleanuparr/photo.jpg" ] && echo yes)"
setup; for f in cleanuparr events users; do mv "$USHARE/$f.db" "$U/"; done
check "delete, share without a database: kept, reported" "0 1, 0 16 1" "$(uninstall true "$UVAR" "$USHARE"), $(left)"
setup nolink
check "delete, empty variables" "0 2, 7 19 1" "$(uninstall true "" ""), $(left)"
check "delete, volume as a path" "0 2, 7 19 1" "$(uninstall true "$U/vol1" "$U/vol1"), $(left)"
mkdir -p "$U/home/Cleanuparr" "$U/home/cleanuparr"; touch "$U/home/Cleanuparr/users.db"; cp "$UVAR/settings" "$U/home/cleanuparr/"
check "delete, outside /vol*" "0 2, 7 19 1" "$(uninstall true "$U/home/cleanuparr" "$U/home/Cleanuparr"), $(left)"
check "outside: nothing deleted" "1 1" "$(n "$U/home/Cleanuparr") $(n "$U/home/cleanuparr")"
setup nolink; data_files "$UVAR"
check "delete, data in TRIM_PKGVAR, no share" "0 1, 0 19 1" "$(uninstall true "$UVAR" ""), $(left)"

# A parent folder is swapped for a link to a folder with the same file names,
# just before the first deletion in the share.
setup; mkdir -p "$W/swap" "$U/vol1/target/Cleanuparr"; data_files "$U/vol1/target/Cleanuparr"
mv "$UVAR" "$U/oldvar"; mkdir "$UVAR"
cat > "$W/swap/rm" <<SH
#!/bin/bash
[ -L "$U/vol1/@appshare" ] || { mv "$U/vol1/@appshare" "$U/vol1/@old" && ln -s "$U/vol1/target" "$U/vol1/@appshare"; }
exec /bin/rm "\$@"
SH
chmod 755 "$W/swap/rm"
r="$(PATH="$W/swap:$PATH" uninstall true "$UVAR" "$USHARE")"
check "parent folder swapped: target intact, our files deleted" "19 0" "$(n "$U/vol1/target/Cleanuparr") $(n "$U/vol1/@old/Cleanuparr")"

# The same swap between the resolution of the path and the cd into it.
setup; mkdir -p "$W/swap2" "$U/vol1/target/Cleanuparr"; data_files "$U/vol1/target/Cleanuparr"
cat > "$W/swap2/readlink" <<SH
#!/bin/bash
/bin/readlink "\$@"; r=\$?
[ "\$*" != "-f -- $USHARE" ] || { mv "$U/vol1/@appshare" "$U/vol1/@old" && ln -s "$U/vol1/target" "$U/vol1/@appshare"; }
exit \$r
SH
chmod 755 "$W/swap2/readlink"
r="$(PATH="$W/swap2:$PATH" uninstall true "$UVAR" "$USHARE")"
check "parent folder swapped before the cd: nothing deleted, reported" "0 1 19 19" "$r $(n "$U/vol1/target/Cleanuparr") $(n "$U/vol1/@old/Cleanuparr")"

# A folder mounted in logs/: needs a private mount namespace.
if unshare -Urm true 2>/dev/null; then
  setup; mkdir "$USHARE/logs/my movies"
  export -f uninstall; export W U UVAR USHARE
  r="$(unshare -Urm bash -c 'mount --bind "$U/vol1/Movies" "$USHARE/logs/my movies" && uninstall true "$UVAR" "$USHARE"')"
  check "mount in logs/: refused, reported" "0 2" "$r"
  check "mount in logs/: films kept, the rest deleted" "0 3 1" "$(left)"
  setup nolink; mkdir "$U/vol1/Disk 1"; mv "$U/vol1/@appshare" "$U/vol1/Disk 1/"
  export D="$U/vol1/Disk 1/@appshare/Cleanuparr"; mkdir "$D/logs/m"
  r="$(unshare -Urm bash -c 'mount --bind "$U/vol1/Movies" "$D/logs/m" && uninstall true "$UVAR" "$D"')"
  check "mount in logs/, 'Disk 1' in the path: films kept, reported" "0 2 1" "$r $(n "$U/vol1/Movies")"
  # mountinfo writes these characters in octal, here followed by a digit.
  sed -n '/^has_mount()/,/^}/p' "$W/cmd/uninstall_callback" > "$W/has_mount"
  for c in ' ' $'\t' $'\n' '\' '#'; do
    export D="$U/vol1/x${c}1"; mkdir -p "$D/logs/m" "$D/logs2"
    r="$(unshare -Urm bash -c '. "$W/has_mount"; mount --bind "$U/vol1/Movies" "$D/logs/m"; has_mount "$D/logs"; echo -n $?; has_mount "$D/logs2"; echo $?')"
    check "mount found after $(printf %q "$c")1 in the path, not in the folder next to it" 01 "$r"
  done
else
  echo "skip mount in logs/ (no unprivileged user namespace here)"
fi

if [ "$fails" -eq 0 ]; then echo "All checks passed."; else echo "$fails check(s) failed."; exit 1; fi
