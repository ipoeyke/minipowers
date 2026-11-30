# Shared helpers for tests/scripts/test-*.sh; source it, do not run it.
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
SCRIPTS=$ROOT/skills/subagent-driven-development/scripts
FIXTURES=$ROOT/tests/scripts/fixtures

_pass=0
_fail=0

# Create a throwaway git repository and cd into it.
new_repo() {
  local d
  d=$(mktemp -d)
  git init -q "$d"
  git -C "$d" config user.name "Test"
  git -C "$d" config user.email "test@example.com"
  cd "$d" || return 1
}

_ok() { echo "ok - $1"; _pass=$((_pass + 1)); }
_not_ok() {
  echo "not ok - $1"
  printf '  expected: %s\n  actual:   %s\n' "$2" "$3"
  _fail=$((_fail + 1))
}

assert_eq() {
  if [ "$2" = "$3" ]; then _ok "$1"; else _not_ok "$1" "$2" "$3"; fi
}

assert_contains() {
  case $3 in
    *"$2"*) _ok "$1" ;;
    *) _not_ok "$1" "contains: $2" "$3" ;;
  esac
}

assert_not_contains() {
  case $3 in
    *"$2"*) _not_ok "$1" "absent: $2" "$3" ;;
    *) _ok "$1" ;;
  esac
}

assert_status() {
  if [ "$2" = "$3" ]; then _ok "$1"; else _not_ok "$1" "exit $2" "exit $3"; fi
}

# Print the totals and exit 1 if any assertion failed.
finish() {
  echo "$_pass passed, $_fail failed"
  [ "$_fail" -eq 0 ]
  exit $?
}
