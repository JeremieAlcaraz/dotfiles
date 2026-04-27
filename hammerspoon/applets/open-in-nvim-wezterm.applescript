on open theFiles
	repeat with f in theFiles
		set p to POSIX path of (f as alias)
		set b64url to do shell script "/bin/echo -n " & quoted form of p & " | /usr/bin/base64 | /usr/bin/tr -d '\n' | /usr/bin/tr '+/' '-_' | /usr/bin/tr -d '='"
		do shell script "/usr/bin/open " & quoted form of ("hammerspoon://finder_wezterm_nvim_open?path_b64=" & b64url)
	end repeat
end open

on run
	-- no-op when launched without files
	return
end run
