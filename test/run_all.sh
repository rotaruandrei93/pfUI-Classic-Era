#!/bin/bash
# Runs every offline check: Lua 5.1 syntax of all files, the unit tests, the 1.14.2 API check
# and the mock client session. Needs lua5.1/luac5.1, python3 and git (first run downloads the
# reference sources, about 20 MB, into test/.cache).
#
#   test/run_all.sh            everything
#   test/run_all.sh quick      syntax + unit tests only
set -u
cd "$(dirname "$0")/.."
ROOT=$(pwd)
CACHE=${PFUI_TEST_CACHE:-$ROOT/test/.cache}
UI_TAG=1.14.2                                   # Gethe/wow-ui-source tag (build 42214)
RES_COMMIT=938a761                               # Ketho/BlizzardInterfaceResources "1.14.2 (42214)"
fail=0

echo "== syntax (luac5.1 -p)"
bad=0
while IFS= read -r f; do luac5.1 -p "$f" || bad=$((bad + 1)); done < <(find pfUI test tools -name '*.lua' -not -path '*/.cache/*')
echo "   $bad file(s) with syntax errors"; [ $bad -eq 0 ] || fail=1

echo "== unit tests"
for t in test/test_*.lua; do
  out=$(lua5.1 "$t" 2>&1 | tail -1); echo "   $(basename "$t"): $out"
  case "$out" in *", 0 failed"*) ;; *) fail=1 ;; esac
done
python3 tools/wrapscripts.py --check $(find pfUI -name '*.lua' -not -path 'pfUI/compat/*' -not -path 'pfUI/env/*') \
  && echo "   every SetScript/HookScript handler goes through pfScript" || fail=1
# WoW's Lua has no implicit `arg` in vararg functions (desktop Lua 5.1 still has it: the mock can't see it)
python3 tools/argcheck.py $(find pfUI -name '*.lua') \
  && echo "   no vararg function reads the Lua 5.0 implicit arg table" || fail=1
# Windows cannot read a file or folder named like a device (aux, con, nul, prn, com1, lpt1, ...),
# with or without an extension: the game then finds it empty
bad=$(find pfUI | awk -F/ '{print $NF}' | grep -iE '^(con|prn|aux|nul|com[0-9]|lpt[0-9])(\..*)?$')
if [ -n "$bad" ]; then echo "   names Windows cannot read: $bad"; fail=1; else echo "   no file or folder named like a Windows device"; fi
# a handler saved with GetScript and called with nothing: 1.14's take the frame and values as parameters
python3 tools/savedscripts.py pfUI \
  && echo "   every saved script handler is called with its frame (pfUI.api.CallScript)" || fail=1
# Lua 5.0 loops over a table given directly (for k, v in t) stop the code on 5.1
python3 tools/lua50.py --check $(find pfUI -name '*.lua' -not -path '*/db/*') \
  && echo "   no Lua 5.0 table loops" || fail=1

[ "${1:-}" = "quick" ] && exit $fail

mkdir -p "$CACHE"
if [ ! -d "$CACHE/ui/.git" ]; then
  git init -q "$CACHE/ui" && git -C "$CACHE/ui" fetch -q --depth 1 https://github.com/Gethe/wow-ui-source.git tag "$UI_TAG" \
    && git -C "$CACHE/ui" checkout -q FETCH_HEAD
fi
if [ ! -d "$CACHE/res/.git" ]; then
  git init -q "$CACHE/res" && git -C "$CACHE/res" fetch -q --shallow-since=2022-02-01 https://github.com/Ketho/BlizzardInterfaceResources.git tag 1.14.3 \
    && git -C "$CACHE/res" checkout -q "$RES_COMMIT"
fi
mkdir -p "$CACHE/gen" Interface/AddOns
ln -sfn ../../pfUI Interface/AddOns/pfUI
[ -f "$CACHE/gen/ui.lua" ] && [ "$CACHE/gen/ui.lua" -nt tools/mkclient.py ] || python3 tools/mkclient.py "$CACHE/ui" "$CACHE/gen/ui.lua"
python3 tools/mkclient.py "$CACHE/ui" "$CACHE/gen/pfui.lua" pfUI/pfUI.toc 2> "$CACHE/loadwarn.txt" >/dev/null
# the client's load warnings for pfUI's files (a file it cannot open, a template defined twice, ...)
if [ -s "$CACHE/loadwarn.txt" ]; then sed 's/^/   /' "$CACHE/loadwarn.txt" | head -20; fail=1
else echo "   no client load warnings for pfUI's XML"; fi

echo "== mock 1.14.2 client: login, config pages, every window, a fight, chat"
# the layout check's baseline: the same windows with every pfUI skin off (Blizzard's own layout);
# the session below reports only the layout findings pfUI adds
(ulimit -v 4000000; SKINS_OFF=1 LAYOUT_DUMP="$CACHE/layout_base.txt" timeout 300 lua5.1 test/client/boot.lua "$CACHE/ui" "$CACHE/res/Resources" "$CACHE/gen" test/client/scenario_session.lua) \
  > "$CACHE/skins_off.txt" 2>&1
(ulimit -v 4000000; LAYOUT_BASELINE="$CACHE/layout_base.txt" DUMP_NAMES="$CACHE/names.txt" timeout 300 lua5.1 test/client/boot.lua "$CACHE/ui" "$CACHE/res/Resources" "$CACHE/gen" test/client/scenario_session.lua) \
  > "$CACHE/session.txt" 2>&1
grep "^== " "$CACHE/session.txt" | grep -v "^== new fields" | sed 's/^/   /'
grep -q "^== scenario checks: [0-9]* passed, 0 failed" "$CACHE/session.txt" || fail=1
grep -q "^== pfUI errors: 0 distinct" "$CACHE/session.txt" || fail=1
grep -q "^== protected frame changes during combat from pfUI: 0" "$CACHE/session.txt" || fail=1
grep -q "not allowed: 0$" "$CACHE/session.txt" || fail=1
grep -q "^== pictures in pfUI's folder that pfUI set and that are not there (1.14 draws them green): 0$" "$CACHE/session.txt" || fail=1
python3 tools/texcheck.py pfUI || fail=1
grep -q "^== layout findings in skinned windows: 0 " "$CACHE/session.txt" || fail=1
echo "   (full report: $CACHE/session.txt)"

# the same session with each of pfUI's built-in profiles (a profile turns on modules and options
# the defaults leave off: Nostalgia found the hover and chat errors of build 38)
echo "== mock session per built-in profile"
for p in Modern Nostalgia Legacy Adapta Light Slim; do
  (ulimit -v 4000000; LAYOUT_BASELINE="$CACHE/layout_base.txt" PROFILE=$p timeout 300 lua5.1 test/client/boot.lua "$CACHE/ui" "$CACHE/res/Resources" "$CACHE/gen" test/client/scenario_session.lua) \
    > "$CACHE/profile_$p.txt" 2>&1
  echo "   $p: $(grep '^== pfUI errors' "$CACHE/profile_$p.txt" | sed 's/== //'), $(grep '^== scenario checks' "$CACHE/profile_$p.txt" | sed 's/== //'), $(grep '^== layout findings' "$CACHE/profile_$p.txt" | sed 's/== layout findings in skinned windows: \([0-9]*\).*/\1 layout findings/')"
  grep -q "^== pfUI errors: 0 distinct" "$CACHE/profile_$p.txt" || fail=1
  grep -q "^== layout findings in skinned windows: 0 " "$CACHE/profile_$p.txt" || fail=1
done

# every on/off option on (from the default config this session ends with): code paths the
# defaults and the profiles leave off run too
echo "== mock session with every option on"
(ulimit -v 4000000; DUMP_CONFIG="$CACHE/config_default.lua" timeout 300 lua5.1 test/client/boot.lua "$CACHE/ui" "$CACHE/res/Resources" "$CACHE/gen" test/client/scenario_session.lua) > /dev/null 2>&1
(ulimit -v 4000000; LAYOUT_BASELINE="$CACHE/layout_base.txt" CONFIG_FILE="$CACHE/config_default.lua" ALLON=1 timeout 600 lua5.1 test/client/boot.lua "$CACHE/ui" "$CACHE/res/Resources" "$CACHE/gen" test/client/scenario_session.lua) \
  > "$CACHE/allon.txt" 2>&1
grep "^== pfUI errors\|^== scenario checks\|^== pfUI modules\|^== layout findings" "$CACHE/allon.txt" | sed 's/^/   /'
grep -q "^== pfUI errors: 0 distinct" "$CACHE/allon.txt" || fail=1
grep -q "^== layout findings in skinned windows: 0 " "$CACHE/allon.txt" || fail=1
grep -q "^== scenario checks: [0-9]* passed, 0 failed" "$CACHE/allon.txt" || fail=1

echo "== API check against 1.14.2"
NAMES="$CACHE/names.txt" python3 tools/apicheck.py pfUI "$CACHE/ui" "$CACHE/res/Resources" > "$CACHE/apicheck.txt" 2>&1
grep "^==" "$CACHE/apicheck.txt" | sed 's/^/   /'
echo "   (full list: $CACHE/apicheck.txt)"
python3 tools/methodcheck.py pfUI "$CACHE/ui" "$CACHE/res/Resources" > "$CACHE/methodcheck.txt" 2>&1
grep "^==" "$CACHE/methodcheck.txt" | sed 's/^/   /'
echo "   (full list, to read: $CACHE/methodcheck.txt; pfUI's own functions defined in other ways show up too)"
exit $fail
