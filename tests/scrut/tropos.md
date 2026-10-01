# Tropos deployment alongside local configuration

Phora runs this after `phora sync`. Tropos checks its own compiled content;
this checks only the deployment: harness offers, FAS rules and local configuration.

```scrut
$ python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.."
bin: claude harness deployed
claude: claude harness deployed
codex: codex harness deployed
pi: pi harness deployed
fas: rules deployed from the Tropos pin
local configuration coexists with compiled output
```
