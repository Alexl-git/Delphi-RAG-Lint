; Str<->Float/Date/Time/Currency conversions without an explicit TFormatSettings
; use the GLOBAL locale, so the same code parses/formats differently on machines
; with different regional settings -- a classic cross-machine data bug. Pass a
; TFormatSettings (e.g. a fixed invariant one). 'Single argument' (no settings)
; is approximated by the absence of a comma in the argument list.
; UI ROUND TRIP EXCLUDED (2026-12-21, DEBTRIAGE23, ORM3 SERVER sample: 10 of 20 findings): a conversion whose
; ONLY argument is a plain <control>.Caption / <control>.Text property chain parses text the user sees in his own
; locale, so the global settings are the correct ones. A call with any other argument (a variable, a
; concatenation, a call, another property) still fires. Pinned by DLTester area v230debtriage23.
; 2.7: any letter case, and the unit-qualified call (System.SysUtils.DateToStr).
((exprCall
  entity: [(identifier) (exprDot)] @callee
  args: (exprArgs) @args) @warn
  (#match? @callee "^(?i)((System\\.)?SysUtils\\.)?(StrToFloat|FloatToStr|StrToDate|DateToStr|StrToDateTime|DateTimeToStr|StrToTime|TimeToStr|StrToCurr|CurrToStr)$")
  (#not-match? @args ",")
  (#not-match? @args "(?i)^\\(?\\s*[A-Za-z_][A-Za-z_0-9]*(\\.[A-Za-z_][A-Za-z_0-9]*)*\\.(caption|text)\\s*\\)?$"))
; 2.9: FormatDateTime with a / or : outside of quotes writes the date / time separator of the user, not that character. The call
; has two arguments: a third one is the settings.
((exprCall
  entity: [(identifier) (exprDot)] @callee
  args: (exprArgs . (literalString) @fmt) @args) @warn
  (#match? @callee "^(?i)((System\\.)?SysUtils\\.)?FormatDateTime$")
  (#match? @fmt "^'(?:[^'\"/:]|\"[^\"]*\")*[/:]")
  (#match? @args "^\\(?\\s*'[^']*'\\s*,(?:[^(),]|\\((?:[^()]|\\((?:[^()]|\\([^()]*\\))*\\))*\\))*\\)?$"))
; v151 WID-SCM: Format('...%f...', [..]) without a TFormatSettings (the 3-argument
; overload) formats floats / currency with the user's decimal separator. Only a
; literal format string with a float / number / currency specifier (%f %e %g %n %m,
; any width / non-zero precision; %.0f prints no separator) is flagged; %d / %s / %x formats are locale-neutral, and
; the 3-argument call carries its settings after the array.
((exprCall
  entity: (identifier) @callee
  args: (exprArgs . (literalString) @fmt) @args) @warn
  (#eq? @callee "Format")
  (#match? @fmt "(?i)%[-0-9*:]*([fegnm]|\\.[0-9]*[1-9][0-9]*[fegnm]|\\.[0-9]*[egnm])")
  (#not-match? @args "\\]\\s*,\\s*[A-Za-z]"))
