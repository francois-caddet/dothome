#!/usr/bin/env bash
# Test gitleaks' configuration as dothome builds it (git-checks/gitleaks-config.nix, from gitleaks' own defaults and
# git-checks/rules.toml). Each case writes one file, with values made up here, and gitleaks reads it.
# - The first cases each hold one secret or several, of one kind: its rule must find each once, at the line of its name.
# - The cases none-... hold none: no rule may find anything, in a file that gitleaks has read whole. Only go.sum is not
#   read: its text under another name must then give a finding, so that nothing but its name explains the silence.
# - The cases build-... give the build defaults it must refuse, each with its own message.
# - The cases package-... are for the program's own package (git-checks/package.nix), which must refuse a configuration that
#   committed or convco does not read as it is written, and a tool that says a fault in other words than it looks for.
# Usage: test-git-checks-rules.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-rules.sh (no argument)"
CASES=(
  nix-one-line nix-one-per-line nix-comment nix-comments nix-commented-out yaml-inline yaml-dashes yaml-dashes-comment
  yaml-dashes-comments yaml-dashes-crlf rust-hexadecimal rust-decimal rust-comment rust-comments rust-commented-out
  rust-reference c-one-line c-one-per-line python json hexadecimal-one-digit long-list
  name-psk name-secret name-passw name-psk-capitals name-secret-capitals name-passw-capitals name-with-marks
  url-database url-web url-no-user url-user-variable url-hosts url-200 url-shortest url-allowed-word-inside
  url-digits-question-mark url-token-as-user
  psk-nix psk-json psk-networkmanager psk-crlf psk-rust psk-c psk-go psk-shortest psk-longest psk-spaces psk-signs
  psk-digits psk-hexadecimal-indented psk-blanks-after passphrase-yaml passphrase-prefixes wpa-passphrase
  wpa-passphrase-hostapd wpa-password wpa-passwd psk-raw-one-line psk-raw-block
  github-token github-token-in-lock github-token-beside-go-sum
  allow-above
  key-whole key-patch-removed key-comment-dashes key-no-end key-lone-line key-no-end-certificate key-no-end-signature
  key-no-end-two key-lone-no-end key-joined
  build-no-list build-empty-list build-same-name build-misses-token build-no-key-rule build-other-key-pattern
  package-committed-key package-committed-type package-committed-text
  package-convco-key package-convco-type package-convco-text
  package-nixfmt-words package-committed-words package-convco-words
  none-15-numbers none-15-dashes none-go-sum none-package-lock none-pins none-key-beside-list none-key-in-code
  none-larger-numbers none-allow-line none-allow-nix none-allow-yaml none-url-variable none-url-token none-url-placeholder
  none-url-interpolated none-url-postgres none-url-password none-url-oauth-basic none-url-ssh none-url-port
  none-url-too-short none-url-repeated none-psk-file none-psk-substituted none-psk-interpolated none-psk-variable
  none-psk-unquoted none-psk-in-text none-psk-words-after none-psk-beside-text none-psk-parameter none-psk-prompt
  none-psk-lengths none-psk-repeated none-key-example none-key-examples none-key-lone-line none-psk-raw-ext
)
gc_setup
{ [ -x "$GC_GITLEAKS" ] && [ -s "$GC_RULES" ]; } \
  || could_not_run "fcaddet has no git-checks, whose gitleaks and configuration this test reads"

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
# found CASE RULE LINES FILE: in the text on stdin, RULE finds one secret at each of LINES ("3", or "3 4"), no other.
found() {
  local lines
  scan "$1" "$4"
  lines=$(jq -r --arg rule "$2" 'map(select(.RuleID == $rule) | .StartLine) | sort | join(" ")' "$WORK/report.json") \
    || could_not_run "cannot read gitleaks' report on $1"
  if [ "$READ" = no ]; then
    wrong "$1" "gitleaks does not read $4"
  elif [ "$lines" = "$3" ]; then
    ok "$1"
  else
    wrong "$1" "$2 does not find one secret at each of these lines: $3; found: ${FOUND:-nothing}"
  fi
}
# keys CASE PLACES FILE: in the text on stdin, the two rules of private keys find exactly PLACES, "RULE:LINE" each, in the
# order of the lines and joined with spaces: a block that both rules find, or the wrong one, is wrong.
keys() {
  local places
  scan "$1" "$3"
  places=$(jq -r 'map(select(.RuleID == "private-key" or .RuleID == "private-key-no-end") | [.StartLine, .RuleID])
    | sort | map("\(.[1]):\(.[0])") | join(" ")' "$WORK/report.json") || could_not_run "cannot read gitleaks' report on $1"
  if [ "$READ" = no ]; then
    wrong "$1" "gitleaks does not read $3"
  elif [ "$places" = "$2" ]; then
    ok "$1"
  else
    wrong "$1" "the rules of private keys do not find exactly $2; found: ${FOUND:-nothing}"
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
# one_per_line PREFIX [SUFFIX]: the numbers of N, one per line, each between PREFIX and SUFFIX.
one_per_line() {
  local n
  for n in $N; do printf '%s%s%s\n' "$1" "$n" "${2:-}"; done
}

# The secrets, or what looks like one, start at line 3 of most files, after two ordinary lines.
numbers 16
found nix-one-line key-as-number-list 3 radio.nix <<END
{
  channel = 15;
  network_key = [ $N ];
}
END
# A Nix list with one number per line. $1: what follows its bracket. $2: what follows each number.
nix_list() { printf '{\n  channel = 15;\n  network_key = [%s\n%s\n  ];\n}\n' "$1" "$(one_per_line '    ' "${2:-}")"; }
found nix-one-per-line key-as-number-list 3 radio.nix <<<"$(nix_list "")"
found nix-comment key-as-number-list 3 radio.nix <<<"$(nix_list " # the key of the radio network")"
found nix-comments key-as-number-list 3 radio.nix \
  <<<"$(nix_list $'\n    # The key of the radio network.\n    # It has 16 numbers.' " # one of them")"
found nix-commented-out key-as-number-list 3 radio.nix <<END
{
  channel = 15;
  # network_key = [
$(one_per_line '  #   ')
  # ];
}
END
found yaml-inline key-as-number-list 3 radio.yaml <<END
advanced:
  channel: 15
  network_key: [$LIST]
END
# A YAML list with one dash line per number. $1: what follows its name. $2: what follows each number.
yaml_list() {
  printf 'advanced:\n  channel: 15\n  network_key:%s\n%s\n  adapter: none\n' "$1" "$(one_per_line '    - ' "${2:-}")"
}
found yaml-dashes key-as-number-list 3 radio.yaml <<<"$(yaml_list "")"
found yaml-dashes-comment key-as-number-list 3 radio.yaml <<<"$(yaml_list " # the key of the radio network")"
found yaml-dashes-comments key-as-number-list 3 radio.yaml \
  <<<"$(yaml_list $'\n    # The key of the radio network.\n    # It has 16 numbers.' " # one of them")"
found yaml-dashes-crlf key-as-number-list 3 radio.yaml <<<"$(yaml_list "" | sed 's/$/\r/')"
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
found rust-comments key-as-number-list 3 main.rs <<END
//! The radio.
const CHANNEL: u8 = 15;
const PSK: [u8; 16] = [
    // The key of the radio network.
    // It has 16 numbers.
$(one_per_line '    ' ", // one of them")
];
END
found rust-commented-out key-as-number-list 3 main.rs <<END
//! The radio.
const CHANNEL: u8 = 15;
// const PSK: [u8; 16] = [
$(one_per_line '//     ' ,)
// ];
END
found rust-reference key-as-number-list "3 4" main.rs <<END
//! The radio.
const CHANNEL: u8 = 15;
const PSK: &[u8] = &[$LIST];
const OTHER_PSK: [u8; 16] = [${LIST//,/u8,}u8];
END
found c-one-line key-as-number-list "3 4 5 6" radio.c <<END
/* The radio. */
#define CHANNEL 15
key[16] = { $LIST };
uint8_t psk[] = { ${hexadecimal%, } };
static const unsigned char secret[16] = { /* 16 numbers */ ${hexadecimal%, } };
static const uint8_t network_key [KEY_LENGTH + 1] = {$LIST};
END
found c-one-per-line key-as-number-list 3 radio.c <<END
/* The radio. */
#define CHANNEL 15
static const uint8_t network_key[16] = {
    /* The key of the radio network. */
    /* It has 16 numbers. */
$(one_per_line '    ' ", /* one of them */")
};
END
found python key-as-number-list "3 4" radio.py <<END
"""The radio."""
CHANNEL = 15
NETWORK_KEY = ($LIST)
RADIO = {'network_key': [$LIST]}
END
found json key-as-number-list 3 radio.json <<END
{
  "channel": 15,
  "network_key": [$LIST]
}
END
# 16 numbers, the first of one digit: the 15 others alone are no list.
found hexadecimal-one-digit key-as-number-list 3 main.rs <<END
//! The radio.
const CHANNEL: u8 = 15;
const PSK: [u8; 16] = [0x$((RANDOM % 10)), ${hexadecimal#*, }];
END
# The finding goes to the last number, so that a change of any of them is a change of one of its lines.
sixteen=$N
numbers 32
scan long-list radio.nix <<<"$(nix_list "")"
lines=$(jq -r 'map("\(.StartLine) to \(.EndLine)") | join(", ")' "$WORK/report.json") \
  || could_not_run "cannot read gitleaks' report on long-list"
if [ "$lines" = "3 to 35" ]; then
  ok long-list
else
  wrong long-list "found at lines ${lines:-none}, not once, at lines 3 to 35"
fi
N=$sixteen LIST=${sixteen// /, }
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
named name-with-marks radio.network-key.raw-bytes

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
found url-no-user password-in-url 3 service.yaml <<END
service:
  name: app
  cache: redis://:$value@cache.example:6379/0
END
found url-user-variable password-in-url "3 4" deploy.sh <<END
#!/usr/bin/env bash
DB_USER=app
database="postgres://\$DB_USER:$value@db.example/app"
packages="https://\${PACKAGES_USER}:$value@packages.example/"
END
found url-hosts password-in-url "3 4 5 6 7" service.yaml <<END
service:
  name: app
  variable: postgres://app:$value@\$DB_HOST/app
  interpolated: postgres://app:$value@\${DB_HOST}:5432/app
  placeholder: postgres://app:$value@<host>/app
  ipv6: postgres://app:$value@[::1]:5432/app
  socket: postgres://app:$value@/app?host=/run/postgresql
END
found url-200 password-in-url 3 npmrc <<END
# The private packages.
always-auth=true
registry=https://app:$(fake_text 200)@packages.example/
END
found url-shortest password-in-url 3 service.yaml <<END
service:
  name: app
  database: postgres://app:$(fake_shape 012345)@db.example/app
END
found url-allowed-word-inside password-in-url "3 4" service.yaml <<END
service:
  name: app
  first: postgres://app:password$(fake_shape 01234)@db.example/app
  last: postgres://app:$(fake_shape 01234)password@db.example/app
END
# Digits and a question mark are a port only up to five digits.
found url-digits-question-mark password-in-url "3 4" service.yaml <<END
service:
  name: app
  six: postgres://app:$(fake_shape 012345 0123456789)?$(fake_shape 01234)@db.example/app
  nine: postgres://app:$(fake_shape 012345678 0123456789)?$(fake_shape 01234)@db.example/app
END
# The fixed word x-oauth-basic says that the name is the token.
found url-token-as-user password-in-url 3 notes.md <<END
# Notes

The packages are at https://$value$value:x-oauth-basic@git.example/team/api for now.
END
found psk-nix wifi-or-shared-key 3 wifi.nix <<END
{
  ssid = "home";
  psk = "$value";
}
END
found psk-json wifi-or-shared-key "3 4" wifi.json5 <<END
{
  "ssid": "home",
  "psk": "$value",
  'psk': '$value'
}
END
found psk-rust wifi-or-shared-key "3 4" main.rs <<END
//! The radio.
const SSID: &str = "home";
const WIFI_PSK: &str = "$value";
static OTHER_PSK: &'static str = "$value";
END
found psk-c wifi-or-shared-key "3 4" wifi.c <<END
/* The radio. */
#define SSID "home"
static const char wifi_psk[] = "$value";
static char other_psk [PSK_LENGTH + 1] = "$value";
END
found psk-go wifi-or-shared-key 3 main.go <<END
package main
func main() {
	psk := "$value"
}
END
found psk-shortest wifi-or-shared-key "3 4 5" wifi.conf <<END
# The radio.
ssid="home"
psk="$(fake_shape 01234567)"
psk='$(fake_shape 01234567)'
psk=$(fake_shape 01234567)
END
found psk-longest wifi-or-shared-key "3 4 5" wifi.conf <<END
# The radio.
ssid="home"
psk="$(fake_text 64)"
psk='$(fake_text 64)'
psk=$(fake_text 64)
END
found psk-spaces wifi-or-shared-key "3 4" wifi.nix <<END
{
  ssid = "home";
  psk = "$(fake_text 4) $(fake_text 5) $(fake_text 4)";
  other.psk = '$(fake_text 4) $(fake_text 5) $(fake_text 4)';
}
END
# Between quotes, a sign that is not the first character, the other quote too.
half=$(fake_text 8)
found psk-signs wifi-or-shared-key "3 4 5 6 7" wifi.py <<END
"""The radio."""
SSID = "home"
PSK = "$half\$$half"
PSK = "$half{$half}"
PSK = "$half<$half>"
PSK = "$half'$half"
PSK = '$half"$half'
END
# Eight digits, only four of them different: entropy 1.55.
found psk-digits wifi-or-shared-key 3 wifi.nix <<END
{
  ssid = "home";
  psk = "$(fake_shape 00000123 0123456789)";
}
END
hexadecimal_key=$(od -An -v -tx1 -N 32 /dev/urandom | tr -d ' \n')
# What the tool wpa_passphrase prints, but for its comment, which holds the passphrase.
found psk-hexadecimal-indented wifi-or-shared-key 3 wpa_supplicant.conf <<END
network={
	ssid="home"
	psk=$hexadecimal_key
}
END
# Without quotes, with spaces and tabs at the end of the line, and a carriage return after them.
found psk-blanks-after wifi-or-shared-key "3 4 5 6 7" wifi.conf \
  <<<"$(printf '%s\n' "# The radio." ssid=home "psk=$value " "wpa_psk=$value"$'\t' "wpa_passphrase=$value"$' \t ' \
    $'\t'"psk=$hexadecimal_key  " "psk=$value "$'\r')"
found passphrase-prefixes wifi-or-shared-key "3 4 5" wifi.yaml <<END
wifi:
  ssid: home
  wifi_passphrase: "$value"
  WIFI_PASSPHRASE: "$value"
  wpa2-passphrase: "$value"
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
# Each in a file that holds no other name of the rule.
found wpa-password wifi-or-shared-key 3 wifi.js <<END
const wifi = {
  ssid: "home",
  wpaPassword: "$value",
};
END
found wpa-passwd wifi-or-shared-key "3 4" wifi.sh <<END
#!/usr/bin/env bash
ssid="home"
wpa_passwd="$value"
WPA_PASS="$value"
END
found wpa-passphrase-hostapd wifi-or-shared-key "3 4" hostapd.conf <<END
ssid=home
wpa=2
wpa_passphrase=$value
wpa_psk=$hexadecimal_key
END
found psk-crlf wifi-or-shared-key "3 4" home.nmconnection \
  <<<"$(printf '%s\r\n' '[wifi-security]' key-mgmt=wpa-psk "psk=$value" $'\t'"psk=$hexadecimal_key")"
found psk-networkmanager wifi-or-shared-key 3 home.nmconnection <<END
[wifi-security]
key-mgmt=wpa-psk
psk=$value
END
# NixOS's pskRaw (networking.wireless.networks.NAME.pskRaw), the raw key of 64 hexadecimal digits: on one line, and
# inside a block.
found psk-raw-one-line wifi-or-shared-key 3 wifi.nix <<END
{ ... }:
{
  networking.wireless.networks."home".pskRaw = "$hexadecimal_key";
}
END
found psk-raw-block wifi-or-shared-key 4 wifi.nix <<END
{ ... }:
{
  networking.wireless.networks."home" = {
    pskRaw = "$hexadecimal_key";
  };
}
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
# Only a file named go.sum is never read.
found github-token-beside-go-sum github-pat 3 go.sum.txt <<END
Notes.

The token is $token for now.
END
# Private keys: gitleaks' rule private-key, replaced by two in git-checks/gitleaks-config.nix. private-key takes a block
# up to its last line, five dashes or more in front of it, as in a patch that removes a key or a comment of SQL.
# private-key-no-end takes a block without its last line up to the next first line of any kind, which the block below
# keeps.
key=$(pem "RSA PRIVATE KEY")
keys key-whole private-key:3 server.pem <<<"$(printf 'Notes.\n\n%s\n' "$key")"
keys key-patch-removed private-key:6 key.patch <<END
diff --git a/server.pem b/server.pem
deleted file mode 100644
--- a/server.pem
+++ /dev/null
@@ -1,7 +0,0 @@
$(sed 's/^/-/' <<<"$key")
END
keys key-comment-dashes private-key:2 key.sql <<END
select 1;
$(sed 's/^/--/' <<<"$key")
END
cut=$(pem "PRIVATE KEY" | sed '$d')
keys key-no-end "private-key-no-end:1 private-key:7" server.txt <<<"$(printf '%s\n%s\n' "$cut" "$key")"
# A first line alone, 82 characters of text, then a key.
lone() { printf 'Notes.\n-----BEGIN PRIVATE KEY-----\n%s\n%s\n%s\n' "$(fake_text 40)" "$(fake_text 40)" "$1"; }
keys key-lone-line "private-key-no-end:2 private-key:5" notes.txt <<<"$(lone "$key")"
# A key without its last line, then the first line of a block of any kind, which that block keeps: a certificate, a
# signature, another key without its last line, also below a first line alone.
keys key-no-end-certificate private-key-no-end:1 server.pem <<<"$(printf '%s\n%s\n' "$cut" "$(pem CERTIFICATE)")"
keys key-no-end-signature private-key-no-end:1 notes.txt <<<"$(printf '%s\n%s\n' "$cut" "$(pem "PGP SIGNATURE")")"
keys key-no-end-two "private-key-no-end:1 private-key-no-end:7 private-key:13" server.txt \
  <<<"$(printf '%s\n%s\n%s\n' "$cut" "$cut" "$key")"
keys key-lone-no-end "private-key-no-end:2 private-key-no-end:5 private-key:11" notes.txt <<<"$(lone "$cut$NL$key")"
# A last line with no line break after it, and the first line of the next key on the same line, as cat puts two files
# together: private-key ends at the first, and the second keeps its first line.
keys key-joined "private-key:1 private-key:7" server.pem <<<"$(printf '%s%s\n' "$key" "$key")"
found allow-above key-as-number-list 3 radio.nix <<END
{
  # gitleaks:allow
  network_key = [ $N ];
}
END

# not_built CASE ATTRIBUTE TEXT: the build of that part of the test set fails, and TEXT is in its log.
not_built() {
  if gc_nix build --no-link --print-build-logs "$2"; then
    wrong "$1" "it builds"
  elif gc_grep -F -e "$3" "$WORK/nix.log"; then
    ok "$1"
  else
    tail -n 20 "$WORK/nix.log" | sed 's/^/    /'
    gc_nix_works "$1 fails without its own message"
    wrong "$1" "the build fails without its own message"
  fi
}
not_built build-no-list badDefaults.noList "no list of the file names never read"
not_built build-empty-list badDefaults.emptyList "no list of the file names never read"
not_built build-misses-token badDefaults.missesToken "misses a token in 2 of 3 files"
not_built build-same-name badDefaults.sameName "two rules have the same name"
not_built build-no-key-rule badDefaults.noKeyRule "gitleaks' defaults have no rule private-key"
not_built build-other-key-pattern badDefaults.otherKeyPattern "gitleaks' rule private-key has another pattern than the one replaced here"
for tool in committed convco; do
  for fault in key type text; do
    not_built "package-$tool-$fault" "badPackage.$tool${fault^}" "git-checks: $tool does not read"
  done
done
not_built package-nixfmt-words badPackage.nixfmtWords "git-checks: not refused as it must be: an unformatted file"
for tool in committed convco; do
  not_built "package-$tool-words" "badPackage.${tool}Words" "git-checks: not refused as it must be: an unknown type"
done

# No secret from here on.
sixteen=$N
numbers 15
none none-15-numbers radio.nix <<END
{
  channel = 15;
  network_key = [ $N ];
}
END
none none-15-dashes radio.yaml <<<"$(yaml_list "")"
N=$sixteen LIST=${sixteen// /, }
none none-allow-nix radio.nix <<<"$(nix_list " # gitleaks:allow")"
none none-allow-yaml radio.yaml <<<"$(yaml_list " # gitleaks:allow")"
none none-pins board.nix <<END
{
  channel = 15;
  pins = [ $N ];
}
END
none none-key-beside-list board.yaml <<END
{"key": "pins", "values": [$LIST]}
{"monkey": 1, "pins": [$LIST]}
{ key: speed, values: [$LIST] }
END
# What stands between the name and the list is no type: it is too long, or an equals sign ends it.
none none-key-in-code board.min.js <<END
var board={key:"board",label:"The pins of the board, from the first one"},pins=[$LIST];
var side=open?key:shut=1,pins=[$LIST];
END
# 16 numbers of four digits.
# shellcheck disable=SC2086 # one argument per number
none none-larger-numbers keyboard.nix <<END
{
  layout = "fr";
  keyDelays = [ $(printf '1%03d ' $N)];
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
none none-url-oauth-basic clone.sh <<'END'
git clone https://${GITHUB_TOKEN}:x-oauth-basic@github.com/team/api
git clone https://$TOKEN:x-oauth-basic@github.com/team/api
git clone https://<token>:x-oauth-basic@github.com/team/api
git clone https://{token}:x-oauth-basic@github.com/team/api
git clone https://%s:x-oauth-basic@github.com/team/api
END
address none-url-ssh 'ssh://git@github.com:22/x'
# The text before the at sign is no password: a port, and what follows it.
none none-url-port notes.md <<'END'
Open http://localhost:8080?email=joe@example.com or
http://localhost:65535?email=joe@example.com or
http://localhost:8080/users/joe@example.com.
["http://localhost:8080","joe@example.com"]
END
address none-url-too-short "postgres://app:$(fake_shape 01234)@db.example/app"
# Entropy 2.5, the rule's limit.
address none-url-repeated "postgres://app:$(fake_shape 00112345)@db.example/app"
none none-psk-file wifi.nix <<END
{
  ssid = "home";
  pskFile = "/run/secrets/wifi-psk";
  wpaPasswordFile = "/run/secrets/wifi";
  wpa_passphrase_file = "/run/secrets/wifi";
}
END
# pskRaw = "ext:NAME", as the option's example writes it, names a secret of networking.wireless.secretsFile.
none none-psk-raw-ext wifi.nix <<END
{
  networking.wireless.secretsFile = "/run/secrets/wireless.conf";
  networking.wireless.networks."home".pskRaw = "ext:psk_home";
  networking.wireless.networks."work" = {
    pskRaw = "ext:psk_work";
  };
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
  passphrase = "<the password of your network>";
  passphrase = '<the password of your network>';
  passphrase = '{{ wifi.passphrase | default("none") }}';
  psk = '$PSK_5GHZ';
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
# Without quotes, psk= counts in small letters only, at the start of a line that it fills. An indented one counts only
# with 64 hexadecimal digits after it.
none none-psk-in-text notes.txt <<END
connect(
    psk=wifi_password
)
PSK=wifi_password_file
psk=wifi_password_file is the default.
END

# Without quotes, a value with more words after it on the line does not count, even one as good as a password.
none none-psk-words-after notes.txt <<END
psk=$value is an example.
wpa_psk=$value	and another
wpa_passphrase=$value # with a comment
	psk=$hexadecimal_key is what the tool prints.
END

# What stands between the name and the quoted text is neither a type nor a sign of assignment.
none none-psk-beside-text wifi.jsx <<'END'
const label = <p>Passphrase: <input type="password" /></p>;
const mode = open ? psk : mode == "wpa2-personal";
const hint = psk: the name of your own wireless network as in name="living-room";
wifi.psk:
  file = "/run/secrets/wifi";
END
# The type of a parameter ends at its comma: the text is the value of the next one.
none none-psk-parameter wifi.py <<'END'
def connect(passphrase: str, cipher: str = "aes-256-gcm"):
def join(psk: str, mode="wpa2-personal"):
END
# The quote that closes a label opens no value.
none none-psk-prompt prompt.sh <<'END'
echo -n "Enter passphrase: "; read -s pass; echo "done"
input('Passphrase: '); print('thanks')
console.log("psk:", value, "from", source)
END
none none-psk-lengths wifi.conf <<END
psk="$(fake_shape 0123456)"
psk='$(fake_shape 0123456)'
psk=$(fake_shape 0123456)
psk="$(fake_text 65)"
psk='$(fake_text 65)'
psk=$(fake_text 65)
	psk=${hexadecimal_key:1}
	psk=${hexadecimal_key}0
END
# Entropy 1.5, the rule's limit.
none none-psk-repeated wifi.conf <<END
psk="$(fake_shape 00001122)"
psk=$(fake_shape 00001122 0123456789)
END
# An example of a key, two with a line between, which gitleaks' own pattern took for one key, and a first line alone.
none none-key-example notes.txt <<<"$(example_key)"
none none-key-examples notes.txt <<<"$(printf '%s\nBelow, another one.\n%s\n' "$(example_key)" "$(example_key)")"
none none-key-lone-line notes.txt <<END
Notes.
-----BEGIN PRIVATE KEY-----
The text of a key follows its first line, and it ends with the last line.
END

gc_end "gitleaks' configuration finds every planted secret and gives no false alarm"
