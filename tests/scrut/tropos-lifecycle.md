# Replay the installed Tropos and transitive Loqui pins

Run explicitly after `phora sync`; this test is not a post-sync hook.
It verifies cached, frozen composition without starting a model or fetching.

```scrut
$ set -eu; \
> python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.." --lock; \
> python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.." --snapshot > before.json; \
> phora -C "$TESTDIR/../.." sync --frozen --no-hooks --no-progress > replay.log 2>&1 || { cat replay.log; exit 1; }; \
> phora -C "$TESTDIR/../.." verify > verify.log 2>&1 || { cat verify.log; exit 1; }; \
> (phora -C "$TESTDIR/../../.phora/tropos" sync --frozen --no-hooks --no-progress && phora -C "$TESTDIR/../../.phora/tropos" verify) > input-replay.log 2>&1 || { cat input-replay.log; exit 1; }; \
> python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.." --snapshot > after.json; \
> cmp before.json after.json && echo 'frozen repeat: unchanged; staged copies verified and output links checked'
Tropos source: selected repository commit verified
transitive Loqui: one pinned input shared by all three deployments
frozen repeat: unchanged; staged copies verified and output links checked
```
