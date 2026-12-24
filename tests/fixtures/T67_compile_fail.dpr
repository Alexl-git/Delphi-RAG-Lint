program T67_compile_fail;
{ POSITIVE CONTROL for the compile guard of DLT.V260ps2610a.LegacyCompiled.
  This program must NOT compile: it references an undeclared identifier, so
  dcc64 prints an E2003 `Error:` line. The twin plants a stale exe first and
  needs the guard to report the log anyway. Do not "fix" the identifier. }
{$APPTYPE CONSOLE}
begin
  WriteLn(DeliberatelyUndeclaredIdentifier);  // dl:ok writeln-in-source@b858 -- REVIEWED 2026-09-29: console fixture; stdout IS its result channel
  WriteLn('OK');  // dl:ok writeln-in-source@3b93 -- REVIEWED 2026-09-29: console fixture; stdout IS its result channel
end.
