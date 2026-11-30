unit uNr;

{ Fixture of tests\autotest\run_v161_NORETURN.ps1 (1.61 lane NORETURN, noreturn-contract, falls off the end).
  A line that must report carries the FIRE marker; every other line must stay silent. }

interface

uses
  System.SysUtils;

procedure FailGuard(const AText: string); noreturn;
procedure FailExit(const AText: string); noreturn;
procedure FailCase(AKind: Integer); noreturn;
procedure FailRaise(const AText: string); noreturn;
procedure FailAbort(AKind: Integer); noreturn;
procedure FailChain(const AText: string); noreturn;
procedure FailLoop; noreturn;
procedure Plain(const AText: string);

implementation

procedure FailGuard(const AText: string); // FIRE noreturn-contract
begin
  if AText <> '' then
    raise Exception.Create(AText);
end;

procedure FailExit(const AText: string); // FIRE noreturn-contract
begin
  if AText = '' then
    Exit;
  Abort;
end;

procedure FailCase(AKind: Integer); // FIRE noreturn-contract
begin
  case AKind of
    1: raise Exception.Create('one');
    2: Abort;
  end;
end;

procedure FailRaise(const AText: string);
begin
  raise Exception.Create(AText);
end;

procedure FailAbort(AKind: Integer);
begin
  if AKind = 0 then
    raise Exception.Create('zero')
  else
    Abort;
end;

procedure FailChain(const AText: string);
begin
  if AText = '' then
    Abort;
  FailRaise(AText);
end;

procedure FailLoop;
begin
  while True do
    Sleep(1);
end;

procedure Plain(const AText: string);
begin
  if AText <> '' then
    Beep;
end;

end.