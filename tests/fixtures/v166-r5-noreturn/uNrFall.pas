unit uNrFall;

{ 1.66 R5 fixture: noreturn-contract, the "declared noreturn but a path falls off its end" part,
  held to what dcc64 37.0 itself reports (W1080), measured on this file's shapes 2026-12-04:
    W1080             -> a line marked "// FIRE noreturn-contract" (one finding on that line)
    no W1080          -> silent
  "// NOHINT" marks a routine header that must not get the "not declared noreturn" hint either.
  Pinned by tests\autotest\run_v166_R5_noreturn_falls.ps1. }

interface

uses
  System.SysUtils;

procedure Fail(const AText: string); noreturn;

implementation

procedure Fail(const AText: string);
begin
  raise Exception.Create(AText);
end;

{ a noreturn call inside try..finally: the finally runs, the exception goes on -- no W1080 }
procedure TryFinOnly; noreturn;
var
  X: Integer;
begin
  X := 1;
  try
    Fail('x');
  finally
    X := 0;
  end;
end;

{ the author switched W1080 off for this routine -- no W1080 }
{$WARN INVALID_NORETURN OFF}
procedure Suppressed; noreturn;
begin
  Beep;
end;
{$WARN INVALID_NORETURN ON}

{$PUSHOPT}{$WARN INVALID_NORETURN OFF}
procedure PushSuppressed; noreturn;
begin
  Beep;
end;
{$POPOPT}

{ after POPOPT the warning is back -- W1080 }
procedure AfterPop; noreturn;   // FIRE noreturn-contract
begin
  Beep;
end;

{$WARNINGS OFF}
procedure AllOff; noreturn;
begin
  Beep;
end;
{$WARNINGS ON}

{ ON again after the switch -- W1080 }
procedure AfterOn; noreturn;   // FIRE noreturn-contract
begin
  Beep;
end;

procedure Forwarded(A: Integer); forward;

{ the call comes BEFORE the implementation header that carries noreturn -- W1080 }
procedure BeforeImpl; noreturn;   // FIRE noreturn-contract
begin
  Forwarded(1);
end;

{ declared noreturn on the implementation header only (System.RunErrorAt has this shape) }
procedure Forwarded(A: Integer); noreturn;   // NOHINT
begin
  raise Exception.Create('forwarded');
end;

{ the call comes AFTER that header: the compiler knows -- no W1080 }
procedure AfterImpl; noreturn;
begin
  Forwarded(2);
end;

end.