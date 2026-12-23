; Integer literals that are not in a small set of 'innocent' values may be magic
; numbers that deserve a named constant.
; Exempt list: 0, 1, 2, -1 (sentinels), small common values (3, 4, 8, 10, 100,
; 1000), powers of two used as buffer sizes / bit widths / bit flags
; (4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768,
; 65536), and ALL $-prefixed hex literals (used as bit masks / register values).
; Float literals (anything with a . or an /E exponent: 0.1, 1.5e3) are NOT
; reported: the rule name and message say INTEGER literal, and float magic numbers
; are caught by float-equality-comparison. The regex exempts them via the trailing
; .*[.eE].* alternative (hex literals are exempt earlier, so a hex E is moot).
; CALIBRATION FIX: the exempt list said "small common values (3, 4, 8, 10, ...)"
; but the regex skipped 5, 6, 7, 9 and 11-15 entirely, so a rule called
; LARGE-magic-number was flagging `shl 6`, `if I >= 5` and `array[0..5]`. That
; was 304 findings on drag-lint's own source, the third-largest rule in the
; report, for literals no reader would call large. The regex now matches the
; comment: every integer through 16 is exempt, plus the usual round and
; power-of-two values above it.
; 2.4.0 FPFIX24-8 P2 (REJUDGE24 8/20): also exempt 365 / 366 / 86400 (calendar and seconds-per-day),
; Sleep / Copy arguments (json exclude_if_argument_of), a literal whose own line carries a comment
; (json exclude_if_followed_by) and test units (json exclude_if_file_matches). 0..100 is NOT exempt wholesale.
((literalNumber) @magic
  (#not-match? @magic "^([$][0-9A-Fa-f]+|-?(0|1|2|3|4|5|6|7|8|9|10|11|12|13|14|15|16)|20|24|30|32|50|60|64|90|100|128|180|255|256|360|512|1000|1024|2048|4096|8192|16384|32768|65536|365|366|86400|.*[.eE].*)$"))
