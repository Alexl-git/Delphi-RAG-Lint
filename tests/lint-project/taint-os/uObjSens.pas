unit uObjSens;

{ READ169-ALIAS (1.69, G-66 slice 2): object sensitivity of a field hop. TKeeper.SetCmd stores its
  parameter in FCmd, GetCmd returns FCmd. Each routine writes ParamStr(1) through one reference and
  passes another reference's GetCmd to CreateProcess. Before 1.69 the field was object-insensitive,
  so every routine was reported. Now a routine whose two references are PROVEN different instances
  (two TKeeper.Create, or a fresh instance against a parameter) stays silent; the line list is
  pinned by DLT.V169aliasrule.ObjSensTaint -- edit both together. }

interface

type
  TKeeper = class
  private
    FCmd: string;
  public
    procedure SetCmd(const S: string);
    function GetCmd: string;
  end;

procedure SameInstance;
procedure TwoInstances;
procedure CopiedInstance;
procedure FreshAgainstParam(K1: TKeeper);
procedure ThroughCall(K1: TKeeper);

implementation

uses
  Windows;

function Pick(K: TKeeper): TKeeper;
begin
  Result:= K;
end;

procedure TKeeper.SetCmd(const S: string);
begin
  FCmd:= S;
end;

function TKeeper.GetCmd: string;
begin
  Result:= FCmd;
end;

procedure SameInstance;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  K1: TKeeper;
begin
  K1:= TKeeper.Create;
  K1.SetCmd(ParamStr(1));
  CreateProcess(PChar(K1.GetCmd), nil, nil, nil, False, 0, nil, nil, SI, PI); // FIRE: one instance
end;

procedure TwoInstances;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  K1, K2: TKeeper;
begin
  K1:= TKeeper.Create;
  K2:= TKeeper.Create;
  K1.SetCmd(ParamStr(1));
  K2.SetCmd('notepad.exe');
  CreateProcess(PChar(K2.GetCmd), nil, nil, nil, False, 0, nil, nil, SI, PI); // QUIET: two fresh instances
end;

procedure CopiedInstance;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  K1, K2: TKeeper;
begin
  K1:= TKeeper.Create;
  K2:= K1;
  K1.SetCmd(ParamStr(1));
  CreateProcess(PChar(K2.GetCmd), nil, nil, nil, False, 0, nil, nil, SI, PI); // FIRE: K2 := K1, one instance
end;

procedure FreshAgainstParam(K1: TKeeper);
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  K2: TKeeper;
begin
  K2:= TKeeper.Create;
  K1.SetCmd(ParamStr(1));
  K2.SetCmd('notepad.exe');
  CreateProcess(PChar(K2.GetCmd), nil, nil, nil, False, 0, nil, nil, SI, PI); // QUIET: K2 is created after K1 arrived
end;

procedure ThroughCall(K1: TKeeper);
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  K2: TKeeper;
begin
  K2:= Pick(K1);
  K1.SetCmd(ParamStr(1));
  CreateProcess(PChar(K2.GetCmd), nil, nil, nil, False, 0, nil, nil, SI, PI); // FIRE: Pick may return K1
end;

end.
