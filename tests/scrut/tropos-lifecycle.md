# Replay the installed Tropos and transitive Loqui pins

Run explicitly after `bin/phora-tropos`; this test is not a post-sync hook.
It verifies cached, frozen composition without starting a model or fetching.

```scrut
$ set -eu; \
> python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.." --lock; \
> python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.." --snapshot > before.json; \
> (cd "$TESTDIR/../../.phora/tropos" && phora sync --frozen --no-hooks --no-progress) > replay.log 2>&1 || { cat replay.log; exit 1; }; \
> (cd "$TESTDIR/../../.phora/tropos" && phora verify) > verify.log 2>&1 || { cat verify.log; exit 1; }; \
> python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.." --snapshot > after.json; \
> cmp before.json after.json && echo 'frozen repeat: unchanged; Phora integrity OK'
transitive Loqui: four distinct instances pinned to Tropos export
frozen repeat: unchanged; Phora integrity OK
```
