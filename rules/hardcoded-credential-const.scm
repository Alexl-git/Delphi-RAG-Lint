; 2.12: silent for a value that is a character code (isc_spb_sec_password = #8) and for the entry point of a DLL ('_apr_password_get@12').
; 2.8: silent for a caption or a message ('&Password', 'Password:', several words), a mask character, a GUID, and a name that says it is one
; (PasswordRequired, PasswordHint). LN_authToken = 'authToken' is a table of names.
; A const initialised to a string literal whose name looks like a secret
; (password, token, api key, ...) bakes a credential into the binary (CWE-798).
; Load it from configuration / a secret store instead. Same rule id as the
; assignment form ('hardcoded-credential').
;
; TIGHTENED 2026-08-10 -- this rule was 4-for-4 FALSE POSITIVES on drag-lint's
; own source, and a security rule that is always wrong is worse than no rule:
; people learn to skip the category, including the day it is right.
;
; 1. BARE "token" IS GONE from the name pattern. In a parser/linter/compiler
;    codebase "token" is a LEXICAL token far more often than a credential --
;    it matched AUTO_TOKEN = 'drag-lint:auto' (a doc-comment marker) and
;    RECURSION_TOKEN = '$(DCC_Define)' (an MSBuild macro). The credential sense
;    is essentially always QUALIFIED, so auth/access/refresh/api/bearer/session
;    token still fire while the lexer's own vocabulary does not.
; 2. THE VALUE MUST NOT BE A BUILD MACRO ('$(...)') or a PLACEHOLDER (a literal
;    containing '...', as in usage text like "Password=..."). Neither can be a
;    secret: one is expanded by the build, the other is documentation.
;
; 2.5 FPFIX25-5 -- A CONST THAT NAMES A KEY IS NOT A SECRET. KEY_SECRET = 'password' (a JSON key NAME), FIELD_PASSWORD,
; COL_PWD, HEADER_AUTH_TOKEN hold the NAME of a field, column or header, never its value. Names that start with KEY_ / FIELD_ /
; JSON_ / PROP_ / COL_ / ATTR_ / PARAM_ / HEADER_ are skipped; a const named APP_ADMIN_PASSWORD still fires.
;
; What still fires is unchanged in spirit: a real secret-named const holding a
; real literal -- pinned by tests\lint\hardcoded-credential-const.pas.
((declConst
  name: (identifier) @name
  defaultValue: (defaultValue (literalString) @val)) @warn
  (#match? @name "(?i)(password|passwd|pwd|secret|apikey|api_key|credential|(auth|access|refresh|bearer|session|api)_?token)")
  (#not-match? @name "(?i)^(key|field|json|prop|property|col|column|attr|attribute|param|header|hdr)_")
  (#not-match? @val "^''$")
  (#not-match? @val "\\$\\(")
  (#not-match? @val "\\.\\.\\.")
  (#not-match? @val "^((#[$]?[0-9A-Fa-f]+)+|'_\\w+@[0-9]+')$")
  (#not-match? @val "^'(&[A-Za-z .:?()]*|[A-Za-z &.()-]*[:?]\\s*|[*\\s]*|.|[{][0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-.*)'$")
  (#not-match? @val "(?i)^'(?=[^']*(pass\\s?wor[dt]|passphrase|token|\\bkey|secret|credential|\\bcode|login|logon|user|invalid|enter|required|missing|wrong|error|cannot|please)).*[a-z]{2,}\\s+[a-z]{2,}.*'$")
  (#not-match? @name "(?i)(required|label|caption|hint|prompt|msg|message|error|help|chars?|characters|title|url|path|format|mask)$")
  (#not-match? @warn "(?i)^\\w*(text|name|field|param)\\s*(:[^=]*)?=\\s*'(?!(?=[^']*[0-9])(?=[^']*[a-z])(?![^']*(passw|pwd|secret|token))[^'\\s/\\\\%:]{6,}')")
  (#not-match? @name "^[a-z]{0,2}(Use|Has|Is|Allow|Show|Require)[A-Z]")
  (#not-harmless? @val "names-itself" @name))
