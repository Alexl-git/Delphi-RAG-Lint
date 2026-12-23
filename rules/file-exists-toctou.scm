; A FileExists / DirectoryExists check followed, as the very next act, by opening or reading the SAME path (CWE-367
; time-of-check to time-of-use). Default OFF (FP high: the check is often only a friendly early exit). Destructive acts
; (DeleteFile, RenameFile, RemoveDir, TFile.Delete / Move) are not in the act list: stat-gated-destructive owns those.
; Two forms: the bare then-statement and the first statement of a begin..end then-block. A different path (#eq? fails) and
; `if not FileExists(F)` (a different condition shape) never match.
((if
   condition: (exprCall entity: (_) @chk args: (exprArgs . (_) @p1 .))
   then: (statement (exprCall entity: (_) @act args: (exprArgs . (_) @p2)))) @warn
 (#match? @chk "^(?i)(FileExists|DirectoryExists|TFile\\.Exists|TDirectory\\.Exists)$")
 (#eq? @p1 @p2)
 (#match? @act "(?i)(LoadFromFile|ReadAllText|ReadAllBytes|ReadAllLines|AssignFile|FileOpen|TFileStream\\.Create|TStreamReader\\.Create|OpenRead|OpenText)$"))

((if
   condition: (exprCall entity: (_) @chk args: (exprArgs . (_) @p1 .))
   then: (block (kBegin) . (statement (exprCall entity: (_) @act args: (exprArgs . (_) @p2))))) @warn
 (#match? @chk "^(?i)(FileExists|DirectoryExists|TFile\\.Exists|TDirectory\\.Exists)$")
 (#eq? @p1 @p2)
 (#match? @act "(?i)(LoadFromFile|ReadAllText|ReadAllBytes|ReadAllLines|AssignFile|FileOpen|TFileStream\\.Create|TStreamReader\\.Create|OpenRead|OpenText)$"))
