# Replay the Tropos package and Loqui pins

Run explicitly after `phora sync`; this test is not a post-sync hook.
It verifies cached, frozen composition without starting a model or fetching.

```scrut
$ set -eu; \
> python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.." --lock; \
> phora -C "$TESTDIR/../.." list > before.txt; \
> phora -C "$TESTDIR/../.." sync --frozen --no-hooks --no-progress > replay.log 2>&1 || { cat replay.log; exit 1; }; \
> phora -C "$TESTDIR/../.." verify > verify.log 2>&1 || { cat verify.log; exit 1; }; \
> phora -C "$TESTDIR/../.." list > after.txt; \
> cmp before.txt after.txt && echo 'frozen repeat: unchanged; dependency copies verified and output links checked'
Tropos: one package pin prepared in .tropos
Loqui: one transitive pin inside the package
frozen repeat: unchanged; dependency copies verified and output links checked
```
