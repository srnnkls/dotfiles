# Replay the Tropos package and Loqui pins

Run explicitly after `phora sync`; this test is not a post-sync hook.
It replays the locked Phora deployment without fetching.

```scrut
$ set -eu; \
> phora -C "$TESTDIR/../.." list > before.txt; \
> phora -C "$TESTDIR/../.." sync --frozen --no-hooks --no-progress > replay.log 2>&1 || { cat replay.log; exit 1; }; \
> phora -C "$TESTDIR/../.." verify > verify.log 2>&1 || { cat verify.log; exit 1; }; \
> phora -C "$TESTDIR/../.." list > after.txt; \
> cmp before.txt after.txt && echo 'frozen repeat: unchanged; copies verified'
frozen repeat: unchanged; copies verified
```
