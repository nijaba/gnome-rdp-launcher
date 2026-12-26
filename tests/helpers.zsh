# Shared by the tests. $T is a new temporary folder, used as HOME by installs. Tests delete nothing: macOS clears its
# temporary folders by itself.
HERE=${0:A:h:h}
T=$(mktemp -d "${TMPDIR:-/tmp}/grl-tests.XXXXXX") || exit 1
T=${T:A} FAILED=0
ok() { if eval "$2"; then print -r -- "ok    $1"; else print -r -- "FAIL  $1"; FAILED=1; [[ -f $W ]] && sed 's/^/        /' $W; fi }
settings() {    # settings <file> <line>...
  local f=$1; shift; print -rl -- "FREERDP=$T/freerdp" RDP_HOST=linux.example RDP_USER=alex "$@" >$f
}
install() { HOME=$T zsh $HERE/install.sh "$@" }
