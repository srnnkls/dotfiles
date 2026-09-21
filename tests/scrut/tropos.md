# Complete Tropos deployment alongside local configuration

Run after `bin/phora-tropos`. The Phora post-sync hook checks the complete
compiled inventory, including dependency resources and executable helpers.

```scrut
$ python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.."
Tropos source: selected repository commit verified
claude: 25 skills and transitive Loqui deployed in shared home
codex: 25 skills and transitive Loqui deployed in shared home
pi: 25 skills and transitive Loqui deployed in shared home
local configuration, helpers and native instruction entrypoints OK
OMP: uses the Claude deployment; no duplicate tree
```
