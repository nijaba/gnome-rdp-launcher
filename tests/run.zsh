#!/bin/zsh
# All tests, in about a minute: the groups run at the same time. Exit code 0 only if everything passed.
here=${0:A:h} root=${0:A:h:h} fail=0
for f in $root/*.{sh,zsh}(N) $root/src/*.zsh $here/*.zsh; do zsh -n $f || fail=1; done

# Every test ID is in the plan, and the other way round
used=$(grep -ohE '"[IW][0-9]+ ' $here/*_tests.zsh | tr -d '" ' | sort -u)
plan=$(grep -oE '^\| [IW][0-9]+ ' $root/docs/test-plan.md | tr -d '| ' | sort -u)
[[ -n $used && $used == $plan ]] || { print "FAIL  test IDs and docs/test-plan.md differ"; diff <(print $used) <(print $plan); fail=1 }

# Nothing personal: one pattern per line in tests/personal.local, which git ignores
if [[ -s $here/personal.local ]]; then
  git -C $root grep -I --untracked -niE -f $here/personal.local -- . && { print "FAIL  personal details found"; fail=1 }
else print "note  no tests/personal.local: personal details not checked"; fi

out=$(mktemp -d) || exit 1; typeset -A pids
groups=(install exits more lost lost2 wake stranded dark dark2 again again2)
zsh $here/install_tests.zsh >$out/install 2>&1 & p=$!; pids[install]=$p    # pids[x]=$! would store the text "$!"
for g in $groups[2,-1]; do zsh $here/watcher_tests.zsh $g >$out/$g 2>&1 & p=$!; pids[$g]=$p; done
for g in $groups; do wait $pids[$g] || fail=1; print "== $g"; cat $out/$g; done
(( fail )) && print "\nSome tests FAILED." || print "\nAll tests passed."
exit $fail
