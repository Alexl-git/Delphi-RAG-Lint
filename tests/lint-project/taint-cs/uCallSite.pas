unit uCallSite;

{ TAINT-CS (1.69, G-66 slice 1): a routine's taint summary is applied per call site.
  Stash (global GCmd) and TKeeper.Keep (field FCmd) hand their parameter back through a
  variable they write and then read themselves. Each is called twice: RunTainted* passes
  ParamStr(1), RunClean* passes a constant. Only the tainted call sites reach their sink:
  CreateProcess in RunTaintedGlobal (line 51) and RunTaintedField (line 69). The clean
  sites (lines 59 and 79) were reported before 1.69 because the summary went through
  "every caller of Stash / Keep" instead of the argument at the site. }

interface

procedure RunTaintedGlobal;
procedure RunCleanGlobal;
procedure RunTaintedField;
procedure RunCleanField;

implementation

uses
  Windows;

type
  TKeeper = class
  private
    FCmd: string;
  public
    function Keep(const S: string): string;
  end;

var
  GCmd: string;

function Stash(const S: string): string;
begin
  GCmd:= S;
  Result:= GCmd;
end;

function TKeeper.Keep(const S: string): string;
begin
  FCmd:= S;
  Result:= FCmd;
end;

procedure RunTaintedGlobal;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(PChar(Stash(ParamStr(1))), nil, nil, nil, False, 0, nil, nil, SI, PI);
end;

procedure RunCleanGlobal;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(PChar(Stash('notepad.exe')), nil, nil, nil, False, 0, nil, nil, SI, PI);
end;

procedure RunTaintedField;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  K : TKeeper;
begin
  K:= TKeeper.Create;
  CreateProcess(PChar(K.Keep(ParamStr(1))), nil, nil, nil, False, 0, nil, nil, SI, PI);
end;

procedure RunCleanField;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  K : TKeeper;
begin
  K:= TKeeper.Create;
  CreateProcess(PChar(K.Keep('notepad.exe')), nil, nil, nil, False, 0, nil, nil, SI, PI);
end;

end.
