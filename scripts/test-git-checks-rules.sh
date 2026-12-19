#!/usr/bin/env bash
# Test gitleaks' configuration as dothome builds it (git-checks/gitleaks-config.nix, from gitleaks' own defaults and
# git-checks/rules.toml). Each case writes one file, with values made up here, and gitleaks reads it.
# - The first cases each hold a secret: its rule must find it once, at the line of its name.
# - The cases none-... hold none: no rule may find anything, in a file that gitleaks has read whole. Only go.sum is not
#   read: its text under another name must then give a finding, so that nothing but its name explains the silence.
# - The cases build-... give the build defaults it must refuse, each with its own message.
# Usage: test-git-checks-rules.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-rules.sh (no argument)"
CASES=(
  nix-one-line nix-one-per-line nix-comment yaml-inline yaml-dashes yaml-dashes-comment rust-hexadecimal rust-decimal
  rust-comment json name-psk name-secret name-passw name-psk-capitals name-secret-capitals name-passw-capitals
  url-database url-web
  psk-nix passphrase-yaml wpa-passphrase psk-networkmanager
  github-token github-token-in-lock
  allow-above
  build-no-list build-same-name
  none-15-numbers none-15-dashes none-go-sum none-package-lock none-pins none-allow-line none-allow-nix
  none-allow-yaml none-url-variable none-url-token none-url-placeholder none-url-interpolated none-url-postgres
  none-url-password none-url-ssh none-psk-file none-psk-substituted none-psk-interpolated none-psk-variable
  none-psk-unquoted none-psk-in-text
)
gc_setup

# scan CASE FILE: gitleaks reads the text on stdin as FILE, the one file of a new folder, from inside that folder. Sets
# FOUND to its findings, one "RULE at line LINE" each, joined with ", ", and READ to yes when gitleaks read the whole
# file, else to no: it says how many bytes it read, and reads nothing of a file whose name it skips.
scan() {
  local folder=$WORK/files/$1 report=$WORK/report.json log=$WORK/gitleaks.log status=0 size
  { mkdir -p "$WORK/files" && mkdir "$folder" && mkdir -p "$(dirname "$folder/$2")" && cat >"$folder/$2"; } \
    || could_not_run "cannot write the file of $1"
  size=$(wc -c <"$folder/$2")
  rm -f -- "$report"
  env -i -C "$folder" HOME="$WORK" "$GC_GITLEAKS" dir . --config "$GC_RULES" --no-banner --no-color --exit-code 3 \
    --report-format json --report-path "$report" 2>"$log" || status=$?
  if { [ "$status" -ne 0 ] && [ "$status" -ne 3 ]; } || gc_grep -wE 'ERR|FTL' "$log"; then
    sed 's/^/    /' "$log" >&2
    could_not_run "gitleaks failed on $1 (status $status)"
  fi
  FOUND=$(jq -r 'map("\(.RuleID) at line \(.StartLine)") | join(", ")' "$report") || could_not_run "cannot read gitleaks' report on $1"
  READ=no
  if gc_grep -F "scanned ~$size bytes" "$log"; then READ=yes; fi
}
# found CASE RULE LINE FILE: in the text on stdin, RULE finds one secret, at LINE.
found() {
  local lines
  scan "$1" "$4"
  lines=$(jq -r --arg rule "$2" 'map(select(.RuleID == $rule) | .StartLine | tostring) | join(" ")' "$WORK/report.json") \
    || could_not_run "cannot read gitleaks' report on $1"
  if [ "$READ" = no ]; then
    wrong "$1" "gitleaks does not read $4"
  elif [ "$lines" = "$3" ]; then
    ok "$1"
  else
    wrong "$1" "$2 does not find one secret, at line $3; found: ${FOUND:-nothing}"
  fi
}
# none CASE FILE: in the text on stdin, read whole, no rule finds anything.
none() {
  scan "$1" "$2"
  if [ "$READ" = no ]; then
    wrong "$1" "gitleaks does not read $2"
  elif [ -n "$FOUND" ]; then
    wrong "$1" "found: $FOUND"
  else
    ok "$1"
  fi
}
# numbers COUNT: sets N to COUNT made-up numbers, separated by spaces, and LIST to the same separated by ", ".
numbers() {
  N=$(fake_numbers "$1" | paste -sd ' ')
  LIST=${N// /, }
}
# one_per_line PREFIX: the numbers of N, one per line, each after PREFIX.
one_per_line() {
  local n
  for n in $N; do printf '%s%s\n' "$1" "$n"; done
}

# The secret, or what looks like one, starts at line 3 of each file, after two ordinary lines.
numbers 16
found nix-one-line key-as-number-list 3 radio.nix <<END
{
  channel = 15;
  network_key = [ $N ];
}
END
# A Nix list with one number per line. $1: what follows its bracket.
nix_list() { printf '{\n  channel = 15;\n  network_key = [%s\n%s\n  ];\n}\n' "$1" "$(one_per_line '    ')"; }
found nix-one-per-line key-as-number-list 3 radio.nix <<<"$(nix_list "")"
found nix-comment key-as-number-list 3 radio.nix <<<"$(nix_list " # the key of the radio network")"
found yaml-inline key-as-number-list 3 radio.yaml <<END
advanced:
  channel: 15
  network_key: [$LIST]
END
# A YAML list with one dash line per number. $1: what follows its name.
yaml_list() { printf 'advanced:\n  channel: 15\n  network_key:%s\n%s\n  adapter: none\n' "$1" "$(one_per_line '    - ')"; }
found yaml-dashes key-as-number-list 3 radio.yaml <<<"$(yaml_list "")"
found yaml-dashes-comment key-as-number-list 3 radio.yaml <<<"$(yaml_list " # the key of the radio network")"
# shellcheck disable=SC2086 # one argument per number
hexadecimal=$(printf '0x%02x, ' $N)
found rust-hexadecimal key-as-number-list 3 main.rs <<END
//! The radio.
const CHANNEL: u8 = 15;
const PSK: [u8; 16] = [${hexadecimal%, }];
END
found rust-decimal key-as-number-list 3 main.rs <<END
//! The radio.
const CHANNEL: u8 = 15;
const PSK: [u8; 16] = [$LIST];
END
found rust-comment key-as-number-list 3 main.rs <<END
//! The radio.
const CHANNEL: u8 = 15;
const PSK: [u8; 16] = [ // the key of the radio network
    ${hexadecimal%, },
];
END
found json key-as-number-list 3 radio.json <<END
{
  "channel": 15,
  "network_key": [$LIST]
}
END
# named CASE NAME
named() {
  found "$1" key-as-number-list 3 names.nix <<END
{
  channel = 15;
  $2 = [ $N ];
}
END
}
named name-psk wifi_psk
named name-secret shared_secret
named name-passw password_bytes
named name-psk-capitals WIFI_PSK
named name-secret-capitals SHARED_SECRET
named name-passw-capitals PASSWORD_BYTES

value=$(fake_text 20)
found url-database password-in-url 3 service.yaml <<END
service:
  name: app
  database: postgres://app:$value@db.example/app
END
found url-web password-in-url 3 notes.md <<END
# Notes

The packages are at https://user:$value@host.example/ for now.
END
found psk-nix wifi-or-shared-key 3 wifi.nix <<END
{
  ssid = "home";
  psk = "$value";
}
END
found passphrase-yaml wifi-or-shared-key 3 wifi.yaml <<END
wifi:
  ssid: home
  passphrase: "$value"
END
found wpa-passphrase wifi-or-shared-key 3 hotspot.sh <<END
#!/usr/bin/env bash
ssid='home'
wpa_passphrase='$value'
END
found psk-networkmanager wifi-or-shared-key 3 home.nmconnection <<END
[wifi-security]
key-mgmt=wpa-psk
psk=$value
END

token=$(fake_token)
found github-token github-pat 3 notes.txt <<END
Notes.

The token is $token for now.
END
found github-token-in-lock github-pat 3 package-lock.json <<END
{
  "lockfileVersion": 3,
  "resolved": "https://packages.example/one.tgz?token=$token"
}
END
found allow-above key-as-number-list 3 radio.nix <<END
{
  # gitleaks:allow
  network_key = [ $N ];
}
END

# not_built CASE ATTRIBUTE TEXT: the build from those defaults fails, and TEXT is in its log.
not_built() {
  if gc_nix build --no-link --print-build-logs "badDefaults.$2" 2>"$WORK/nix.log"; then
    wrong "$1" "the configuration builds"
  elif gc_grep -F -e "$3" "$WORK/nix.log"; then
    ok "$1"
  else
    tail -n 20 "$WORK/nix.log" | sed 's/^/    /'
    gc_nix_works "$1 fails without its own message"
    wrong "$1" "the build fails without its own message"
  fi
}
not_built build-no-list noList "no list of the file names never read"
not_built build-same-name sameName "two rules have the same name"

# No secret from here on.
named_list=$N
numbers 15
none none-15-numbers radio.nix <<END
{
  channel = 15;
  network_key = [ $N ];
}
END
none none-15-dashes radio.yaml <<<"$(yaml_list "")"
N=$named_list
none none-allow-nix radio.nix <<<"$(nix_list " # gitleaks:allow")"
none none-allow-yaml radio.yaml <<<"$(yaml_list " # gitleaks:allow")"
none none-pins board.nix <<END
{
  channel = 15;
  pins = [ $N ];
}
END
none none-allow-line radio.nix <<END
{
  network_key = [ $N ]; # gitleaks:allow
  database = "postgres://app:$value@db.example/app"; # gitleaks:allow
  psk = "$value"; # gitleaks:allow
}
END

# sum BYTES: the checksum of that many random bytes, in base64.
sum() { head -c "$1" /dev/urandom | base64 -w 0; }
go_sum=""
for minor in {1..20}; do
  go_sum+="module.example/team/api v1.$minor.0 h1:$(sum 32)"$'\n'
  go_sum+="module.example/team/api v1.$minor.0/go.mod h1:$(sum 32)"$'\n'
done
scan cargo-sum cargo.sum <<<"$go_sum"
under_another_name=$FOUND
scan go-sum go.sum <<<"$go_sum"
at_the_top=$FOUND
scan go-sum-in-a-folder tools/go.sum <<<"$go_sum"
if [ -z "$under_another_name" ]; then
  wrong none-go-sum "its text gives no finding under another name either, so the case proves nothing"
elif [ -n "$at_the_top$FOUND" ]; then
  wrong none-go-sum "found: $at_the_top $FOUND"
else
  ok none-go-sum
fi
none none-package-lock package-lock.json <<END
{
  "lockfileVersion": 3,
  "packages": {
    "node_modules/js-tokens": {
      "version": "4.0.0",
      "resolved": "https://registry.npmjs.org/js-tokens/-/js-tokens-4.0.0.tgz",
      "integrity": "sha512-$(sum 64)"
    },
    "node_modules/object-keys": {
      "version": "1.1.1",
      "resolved": "https://registry.npmjs.org/object-keys/-/object-keys-1.1.1.tgz",
      "integrity": "sha512-$(sum 64)"
    }
  }
}
END

# address CASE ADDRESS
address() {
  none "$1" service.yaml <<END
service:
  name: app
  address: $2
END
}
# Whatever the rule, gitleaks' defaults already allow a value that is $NAME, ${NAME} or @NAME@, with only letters and
# underscores in the name. The cases ...-interpolated and none-psk-unquoted hold other forms, which our rules leave out.
# shellcheck disable=SC2016 # the variables are the text itself
{
  address none-url-variable 'postgres://app:${DB_PASSWORD}@db.example/app'
  address none-url-token 'https://user:$TOKEN@host.example/'
}
# shellcheck disable=SC2016
none none-url-interpolated service.sh <<'END'
nix="postgres://app:${cfg.dbPassword}@db.example/app"
shell="postgres://app:$DB2_PASSWORD@db.example/app"
python=f"postgres://app:{db_password}@db.example/app"
END
address none-url-placeholder 'https://user:<password>@host.example/'
address none-url-postgres 'postgres://postgres:postgres@localhost:5432/test'
address none-url-password 'postgres://user:password@localhost/db'
address none-url-ssh 'ssh://git@github.com:22/x'
none none-psk-file wifi.nix <<END
{
  ssid = "home";
  pskFile = "/run/secrets/wifi-psk";
}
END
none none-psk-substituted wifi.nix <<END
{
  ssid = "home";
  psk = "@wifi_psk@";
}
END
none none-psk-interpolated wifi.nix <<'END'
{
  psk = "${cfg.wifiPsk}";
  passphrase = "{wifi_password}";
  wpa_passphrase = "<wifi-password>";
  psk = "$PSK_5GHZ";
}
END
none none-psk-variable home.nmconnection <<'END'
[wifi-security]
key-mgmt=wpa-psk
psk=$WIFI_PSK
END
none none-psk-unquoted home.nmconnection <<'END'
psk=${WIFI_PSK:-none}
psk={wifi_password}
psk=<wifi-password>
psk=$PSK_5GHZ
END
# Without quotes, only NetworkManager's own form counts: psk in small letters, at the start of a line that it fills.
none none-psk-in-text notes.txt <<END
connect(
    psk=wifi_password
)
PSK=wifi_password_file
psk=wifi_password_file is the default.
END

gc_end "gitleaks' configuration finds every planted secret and gives no false alarm"
