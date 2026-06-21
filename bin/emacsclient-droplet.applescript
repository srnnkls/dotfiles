-- Source for ~/Applications/EmacsClient.app (bundle id dev.srnnkls.emacsclient),
-- the LaunchServices handler that opens files in the Emacs server. Focus is via
-- `open -a` (LaunchServices): on macOS 14+ a `tell ... activate` self-activation
-- is ignored while another app is frontmost.
-- TODO(emacs-mac#138): restore `tell ... activate` once native focus ships -- https://github.com/jdtsmith/emacs-mac/pull/138
-- Rebuild:  osacompile -o ~/Applications/EmacsClient.app/Contents/Resources/Scripts/main.scpt bin/emacsclient-droplet.applescript
--           codesign --force --deep -s - ~/Applications/EmacsClient.app

on open theFiles
	set args to ""
	repeat with f in theFiles
		set args to args & " " & quoted form of POSIX path of f
	end repeat
	do shell script "/usr/local/bin/emacsclient -n" & args
	do shell script "open -a /Applications/Emacs.app"
end open

on run
	do shell script "open -a /Applications/Emacs.app"
end run
