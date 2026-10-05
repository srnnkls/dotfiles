# Tropos deployment alongside local configuration

Phora runs this after `phora sync`. Tropos checks its own compiled content;
this checks only the deployment: henia's harness installs, the helpers and FAS
rules Phora deploys from Tropos, and local configuration.

```scrut
$ python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.."
claude: henia install deployed
codex: henia install deployed
omp: henia install deployed
pi: henia install deployed
bin: peer and issue helpers deployed from Tropos
fas: rules deployed from Tropos
local configuration coexists with compiled output
```
