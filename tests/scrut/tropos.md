# Tropos deployment alongside local configuration

Phora runs this after `phora sync`. Tropos checks its own compiled content;
this checks only the deployment: Henia slices, FAS rules and local configuration.

```scrut
$ python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.."
bin: Henia slice deployed
claude: Henia slice deployed
codex: Henia slice deployed
pi: Henia slice deployed
fas: rules deployed from the Tropos pin
local configuration coexists with compiled output
```
