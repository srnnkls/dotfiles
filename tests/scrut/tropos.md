# Complete Tropos deployment alongside local configuration

Run after `phora sync`. The Phora post-sync hook checks the complete
compiled inventory, including dependency resources and executable helpers.

```scrut
$ python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.."
claude: 25 skills and transitive Loqui deployed
codex: 25 skills and transitive Loqui deployed
local configuration, helpers and native instruction entrypoints OK
OMP: uses the Claude deployment; no duplicate tree
```
