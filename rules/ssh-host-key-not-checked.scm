; An SSH / SFTP connection that accepts any host key (CWE-295, CWE-322): whoever answers on the
; address is taken for the server, so the password and the data go to the attacker.
; (a) a command line or option text for an SSH client (ssh, scp, sftp, plink, WinSCP) that switches
;     the check off: StrictHostKeyChecking=no / off, a throw-away UserKnownHostsFile, -hostkey=*.
;     accept-new (trust on first use, then check) stays silent.
((literalString) @warn
  (#match? @warn "(?i)\\bStrictHostKeyChecking\\s*[= ]\\s*(no|off)\\b|\\bUserKnownHostsFile\\s*[= ]\\s*(/dev/null|nul)\\b|-hostkey\\s*[= ]\\s*\"*\\*"))
; (b) libcurl through System.Curl: the known-hosts file removed
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (_) . (identifier) @opt . (_) @val .)) @warn
  (#match? @fn "(?i)^curl_easy_setopt$")
  (#match? @opt "(?i)^CURLOPT_SSH_KNOWNHOSTS$")
  (#match? @val "(?i)^nil$"))
; (c) libcurl: a host-key callback that answers "fine" without testing the match result
((defProc
   body: (block (assignment rhs: (identifier) @val) @warn)) @proc
  (#match? @val "(?i)^CURLKHSTAT_FINE(_ADD_TO_FILE)?$")
  (#not-match? @proc "(?i)\\b(if|case)\\b"))
