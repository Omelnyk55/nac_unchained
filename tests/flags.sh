#!/bin/sh
# Tests of the flags of install-all.sh and uninstall-all.sh, on a PC: sh tests/flags.sh
# Stand-in features in a temporary folder. md5sum, sync and reboot are stand-ins too.
REPO=$(cd "$(dirname "$0")/.." && pwd)
SH=${TEST_SH:-dash}
W=$(mktemp -d) || exit 1
trap 'rm -rf "$W"' EXIT
BAD=0
FW=44.07.33.32
mkfifo "$W/open-input" || exit 1

fresh() {      # a new package folder $W/pkg and a new NAC $W/nac with firmware $FW
    rm -rf "$W/pkg" "$W/nac" "$W/bin"; mkdir -p "$W/pkg" "$W/nac" "$W/bin"
    cp -R "$REPO/_framework" "$REPO/install-all.sh" "$REPO/uninstall-all.sh" "$W/pkg/"
    printf '#!/bin/sh\ncat "$1"\n' > "$W/bin/md5sum"           # a marker file holds its own MD5
    printf '#!/bin/sh\nexit 0\n' > "$W/bin/sync"
    printf '#!/bin/sh\necho reboot >> "$NACU_ROOT/ran"\n[ ! -e "$NACU_ROOT/no-reboot" ]\n' > "$W/bin/reboot"
    chmod +x "$W/bin"/*
    sed -n "s/^$FW \([0-9a-f]*\) \(.*\)/\1 \2/p" "$REPO/_framework/fw-detect.sh" | while read -r m p; do
        mkdir -p "$W/nac$(dirname "$p")"; echo "$m" > "$W/nac$p"
    done
    for f in 01_One 04_Four 06_Six; do
        n=${f%%_*}; d=$W/pkg/$f; mkdir -p "$d"
        printf 'NAME=%s\nFIRMWARE=%s\n' "$f" "$FW" > "$d/about.txt"
        cat > "$d/install.sh" <<EOS
ROOT=\$(cd "\$(dirname "\$0")/.." && pwd)
. "\$ROOT/_framework/fw-detect.sh"
fw_confirm $n "\$ROOT" $n || exit 1
[ ! -e "\$NACU_ROOT/fail-$n" ] || exit 1
echo "in $n \${NACU_FEATURE_ANSWER:-}" >> "\$NACU_ROOT/ran"
mkdir -p "\$NACU_ROOT/opt/nac-unchained/features/$n-x"
EOS
        cat > "$d/uninstall.sh" <<EOS
[ ! -e "\$NACU_ROOT/fail-$n" ] || exit 1
echo "un $n" >> "\$NACU_ROOT/ran"
rm -rf "\$NACU_ROOT/opt/nac-unchained/features/$n-x"
EOS
    done
    cp "$REPO/06_AA_Proxy_Cluster_Map/about.txt" "$W/pkg/06_Six/about.txt"
    cp -R "$REPO/06_AA_Proxy_Cluster_Map/bases" "$W/pkg/06_Six/bases"
}
run() {        # INPUT SCRIPT ARGS... -> RC, $W/out, $W/err. INPUT is a printf format; "" = no input at all
    r_in=$1; r_s=$2; shift 2
    printf "$r_in" | PATH="$W/bin:$PATH" NACU_ROOT="$W/nac" NACU_ASK_FW=1 NACU_ASK_FEATURES=1 NACU_ASK_REBOOT=1 \
        "$SH" "$W/pkg/$r_s" "$@" > "$W/out" 2> "$W/err"
    RC=$?
}
run_open() {   # Leave the input pipe open with no data, like an idle SSH channel.
    PATH="$W/bin:$PATH" NACU_ROOT="$W/nac" NACU_ASK_FW=1 NACU_ASK_FEATURES=1 NACU_ASK_REBOOT=1 \
        timeout 5 "$SH" "$W/pkg/install-all.sh" "$@" <>"$W/open-input" > "$W/out" 2> "$W/err"
    RC=$?
}
ran() { [ ! -e "$W/nac/ran" ] || tr '\n' ';' < "$W/nac/ran"; }      # what the stand-ins did, like "in 01 ;reboot;"
check() {      # NAME WANTED-RC WANTED-ran [TEXT that stdout or stderr must have]
    if [ "$RC" = "$2" ] && [ "$(ran)" = "$3" ] && { [ -z "${4:-}" ] || cat "$W/out" "$W/err" | grep -qF -e "$4"; }; then
        echo "ok    $1"
    else
        BAD=$((BAD + 1)); echo "FAIL  $1: rc=$RC ran=$(ran)"; sed 's/^/      /' "$W/out" "$W/err"
    fi
}

# --- the dialogs as they were
fresh; run '01\ny\nn\n' install-all.sh;             check "dialog" 0 "in 01 ;"
fresh; run 'y\ny\n' install-all.sh 01;              check "numbers, piped answers" 0 "in 01 ;reboot;"
fresh; run 'n\n' install-all.sh 01;                 check "answered no" 0 ""
fresh; run '\n' install-all.sh 01;                  check "just Enter is no" 0 ""
fresh; run '' install-all.sh;                       check "dialog without input, no flags" 0 ""
# --- firmware
fresh; run '' install-all.sh 01 --firmware=$FW;     check "firmware flag" 0 "in 01 ;"
fresh; run '' install-all.sh --firmware=$FW 1;      check "flag before the number" 0 "in 01 ;"
fresh; run '01\n' install-all.sh --firmware=$FW;    check "flag in the dialog" 0 "in 01 ;"
fresh; run '' install-all.sh 01;                    check "no answer" 1 "" "--firmware="
fresh; run '01\n' install-all.sh;                   check "no answer in the dialog" 1 "" "--firmware="
fresh; run '' install-all.sh 01 --firmware=44.02.16.52; check "another firmware" 1 "" "$FW"
fresh; run '01\n' install-all.sh --firmware=44.02.16.52; check "another firmware, dialog" 1 "" "$FW"
for v in 1.2.3 unknown ''; do
    fresh; run '' install-all.sh 01 --firmware=$v;  check "not a known version: '$v'" 1 "" "44.02.16.52"
done
fresh; export NACU_FW_OK=44.02.16.52; run '' install-all.sh 01 --firmware=$FW; unset NACU_FW_OK
check "the flag wins over NACU_FW_OK" 0 "in 01 ;"
fresh; run '' 01_One/install.sh --no-reboot --firmware=$FW; check "single installer" 0 "in 01 ;"
fresh; run '' 01_One/install.sh;                    check "single installer, no answer" 1 "" "--firmware="
# --- arguments
fresh; run 'y\n' install-all.sh 01 --bogus;         check "unknown flag" 1 "" "--bogus"
fresh; run '' install-all.sh --firmware=$FW;        check "flags, no numbers, no input" 1 ""
fresh; run '' install-all.sh 01 99 --firmware=$FW --reboot
check "unknown number before any install" 1 "" "99"
fresh; rm "$W/pkg/04_Four/install.sh"; run '' install-all.sh 01 04 --firmware=$FW --no-reboot
check "missing installer before any install" 1 "" "04"
fresh; run '' install-all.sh 01 04 --firmware=$FW --no-reboot
check "two valid numbers in order" 0 "in 01 ;in 04 ;"
fresh; run '' install-all.sh 01 01 --firmware=$FW --no-reboot
check "duplicate number" 1 "" "01"
fresh; run '' install-all.sh 1 --firmware=$FW 01 --no-reboot
check "duplicate after normalization" 1 "" "01"
fresh; run '' install-all.sh 01 '' --firmware=$FW --no-reboot
check "empty argument" 1 ""
fresh; run '' install-all.sh '01 04' --firmware=$FW --no-reboot
check "a single argument cannot select two features" 1 ""
fresh; run '' install-all.sh 01 04 06 --firmware=$FW --no-reboot
check "alternative features" 1 "" "alternatives"
fresh; mkdir -p "$W/nac/opt/nac-unchained/features/04-x"
run '' install-all.sh 01 06 --firmware=$FW --no-reboot
check "already installed alternative" 1 "" "04"
fresh; run '' install-all.sh 01 --firmware=44.02.16.52 --firmware=$FW --no-reboot
check "two firmware versions" 1 "" "--firmware"

# --- base
for b in CIROCCO-3008FL cirocco-3008fl base-cirocco-3008fl; do
    fresh; run '' install-all.sh 6 --firmware=$FW --base=$b; check "base $b" 0 "in 06 cirocco-3008fl;"
done
fresh; run '' install-all.sh 06 --firmware=$FW --base=2;   check "base by number" 0 "in 06 2;"
fresh; cp "$W/pkg/06_Six/bases/base-cirocco-508.config" "$W/pkg/06_Six/bases/mine.config"
run '' install-all.sh 06 --firmware=$FW --base=mine;       check "a base of one's own" 0 "in 06 mine;"
for b in nope 99 ''; do
    fresh; run '' install-all.sh 01 06 --firmware=$FW --base=$b; check "no such base: '$b'" 1 "" "CIROCCO-3008FL"
done
fresh; run '' install-all.sh 01 --firmware=$FW --base=CIROCCO-508; check "base without 06" 1 "" "06"
fresh; mkdir -p "$W/nac/opt/nac-unchained/features/04-x"
run '01 06\n' install-all.sh --firmware=$FW --base=CIROCCO-508;    check "base, 06 left out" 1 "" "06"
fresh; run '' install-all.sh 06 --firmware=$FW;            check "no base, no input" 0 "in 06 ;"
fresh; run_open 06 --firmware=$FW --no-reboot
check "first install, open input, default base" 0 "in 06 ;"
fresh; mkdir -p "$W/nac/opt/nac-unchained/features/06-x"
run_open --firmware=$FW 06
check "update, open input, keep base and skip reboot" 0 "in 06 ;"
fresh; run_open 06 --base=CIROCCO-508 --firmware=$FW --no-reboot
check "explicit preset with open input" 0 "in 06 cirocco-508;"
fresh; run '3\ny\n' install-all.sh 06 --firmware=$FW
check "unattended run ignores queued input" 0 "in 06 ;"
fresh; run '' install-all.sh 01 06 --base=CIROCCO-508 --firmware=$FW --base=CIROCCO-3008FL --no-reboot
check "conflicting presets" 1 "" "--base"
fresh; run '' install-all.sh 06 base=2 --base=3 --firmware=$FW --no-reboot
check "base alias cannot overwrite a preset" 1 "" "--base"
fresh; run '' install-all.sh 06 --base=2 --base=2 --firmware=$FW --no-reboot
check "repeated preset" 1 "" "--base"
fresh; run 'y\n3\nn\n' install-all.sh 06;                  check "base typed as before" 0 "in 06 3;"
fresh; run '06\n3\nn\n' install-all.sh --firmware=$FW
check "interactive selection still asks for the base" 0 "in 06 3;"
# --- reboot
fresh; run 'y\n' install-all.sh 01 --firmware=$FW --no-reboot; check "no reboot" 0 "in 01 ;"
fresh; run '' install-all.sh 01 --firmware=$FW --reboot;   check "reboot" 0 "in 01 ;reboot;"
fresh; touch "$W/nac/fail-06"
run '' install-all.sh 01 06 --firmware=$FW --reboot;       check "no reboot after a failure" 1 "in 01 ;" "not rebooting"
fresh; touch "$W/nac/no-reboot"
run '' install-all.sh 01 --firmware=$FW --reboot;          check "reboot refused" 1 "in 01 ;reboot;"
fresh; run '' install-all.sh 01 --firmware=$FW --reboot --no-reboot; check "both reboot flags" 1 ""

# --- uninstall-all.sh
have() { fresh; mkdir -p "$W/nac/opt/nac-unchained/features/01-x"; }
have; run '1\ny\nn\n' uninstall-all.sh;       check "remove: dialog" 0 "un 01;"
have; run 'y\n' uninstall-all.sh 01;          check "remove: reboot typed" 0 "un 01;reboot;"
have; run '' uninstall-all.sh 01;             check "remove: no input" 0 "un 01;"
have; run 'y\n' uninstall-all.sh --no-reboot 1; check "remove: no reboot" 0 "un 01;"
have; run '' uninstall-all.sh 01 --reboot;    check "remove: reboot" 0 "un 01;reboot;"
have; touch "$W/nac/fail-01"; run '' uninstall-all.sh 01 --reboot; check "remove: failed" 1 ""
have; touch "$W/nac/fail-04"; run '' uninstall-all.sh 01 04 --reboot
check "remove: no reboot after a failure" 1 "un 01;" "not rebooting"
have; touch "$W/nac/no-reboot"; run '' uninstall-all.sh 01 --reboot; check "remove: reboot refused" 1 "un 01;reboot;"
have; run '' uninstall-all.sh 01 --bogus;     check "remove: unknown flag" 1 "" "--bogus"
have; run '' uninstall-all.sh 01 --reboot --no-reboot; check "remove: both reboot flags" 1 ""
have; run '' uninstall-all.sh --no-reboot;    check "remove: flags, no numbers, no input" 1 ""
have; run '' uninstall-all.sh;                check "remove: dialog without input" 0 ""
have; run '' uninstall-all.sh 01 99 --reboot
check "remove: unknown number before any removal" 1 "" "99"
have; run '' uninstall-all.sh 1 --no-reboot 01
check "remove: duplicate after normalization" 1 "" "01"
have; rm "$W/pkg/04_Four/uninstall.sh"; run '' uninstall-all.sh 01 04 --no-reboot
check "remove: missing uninstaller before any removal" 1 "" "04"
have; run '' uninstall-all.sh 04 --no-reboot
check "remove: allow cleanup of a known feature" 0 "un 04;"

# Check the published example as text. Never execute commands from the README.
copy_example=$(grep -F 'tar xf - -C /var/temp/NAC_UNCHAINED' "$REPO/README.md")
case "$copy_example" in
    *"'mkdir /var/temp/NAC_UNCHAINED && tar xf - -C /var/temp/NAC_UNCHAINED'")
        echo "ok    SSH copy requires a new release folder" ;;
    *) echo "FAIL  SSH copy must refuse an existing release folder"; BAD=$((BAD + 1)) ;;
esac

echo; [ "$BAD" = 0 ] && echo "all passed" || { echo "$BAD failed"; exit 1; }
