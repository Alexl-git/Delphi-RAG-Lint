program Leaks;

{$APPTYPE CONSOLE}

uses
  System.SysUtils;

begin
  ReportMemoryLeaksOnShutdown := True;  // FIRE report-memory-leaks-in-release
  {$IFNDEF DEBUG}
  ReportMemoryLeaksOnShutdown := True;  // FIRE report-memory-leaks-in-release
  {$ENDIF}
  {$IFDEF DEBUG}
  ReportMemoryLeaksOnShutdown := True;  // GOOD: under a positive DEBUG guard
  {$ENDIF}
  {$IF DEFINED(DEBUG)}
  ReportMemoryLeaksOnShutdown := True;  // GOOD: IF DEFINED(DEBUG)
  {$IFEND}
  ReportMemoryLeaksOnShutdown := DebugHook <> 0;  // NEAR-MISS: rhs is not the literal True
  ReportMemoryLeaksOnShutdown := False;  // NEAR-MISS: False
  // {$IFDEF DEBUG} in a comment must not open a guard
  ReportMemoryLeaksOnShutdown := True;  // FIRE report-memory-leaks-in-release
  {$IFNDEF RELEASE}
  ReportMemoryLeaksOnShutdown := True;  // GOOD: not RELEASE counts as a debug guard
  {$ENDIF}
  {$IFNDEF NDEBUG}
  {$IFNDEF NOLEAKS}
  ReportMemoryLeaksOnShutdown := True;  // GOOD: nested, the outer entry guards
  {$ENDIF}
  {$ENDIF}
end.
