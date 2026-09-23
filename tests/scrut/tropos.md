# Tropos deployment alongside local configuration

Phora runs this after `phora sync`. Tropos checks its own compiled content;
this checks only the deployment: Henia slices, FAS rules and local configuration.

```scrut
$ python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.."
bin: Henia slice linked
claude: Henia slice linked
codex: Henia slice linked
pi: Henia slice linked
fas: rules linked from the prepared package
local configuration coexists with compiled output
```
