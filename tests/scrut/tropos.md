# Complete Tropos deployment in the Phora probe home

Run after `bin/phora-tropos`. The Phora post-sync hook checks the complete
compiled inventory, including dependency resources and executable helpers.

```scrut
$ python3 "$TESTDIR/check-tropos.py" "$TESTDIR/../.."
Tropos source: selected repository commit verified
claude: 25 skills and transitive Loqui deployed in probe home
codex: 25 skills and transitive Loqui deployed in probe home
pi: 25 skills and transitive Loqui deployed in probe home
omp: 25 skills and transitive Loqui deployed in probe home
helpers and native instruction entrypoints OK
```
