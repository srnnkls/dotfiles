package user

import "list"

// Shared by the rules that protect deployed paths.
_homeRe:        #""?(~|\$HOME|\$\{HOME\}|/Users/[^/"]+|/home/[^/"]+)"?"#
_redirectOutRe: #"^[0-9]*(&?>>?|>\|)"?"#

_destWriter: {
	#path:   _
	command: "cp" | "mv" | "ln" | "install"
	targets: or([for n in list.Range(0, 8, 1) {list.Concat([list.Repeat([string], n), [#path]])}])
} | {
	#path:   _
	command: "cp" | "mv" | "ln" | "install"
	argument_pairs: list.MatchN(>0, {first: "-t" | "--target-directory", second: #path, ...})
}
