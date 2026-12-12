unit uAlias;
{ EXT169-ALIAS (G-57) fixture: interface and object references to one instance, per routine + call summaries.
  Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row ALIAS and ALIAS-DESIGN.md. Line numbers are pinned
  by tests\autotest\run_v169_EXT_ALIAS.ps1 -- edit both together. }

interface

type
  IWork = interface
    ['{6B1D3C52-1E0F-4C8E-9C51-2B7A1D3E4F50}']
    procedure Run;
  end;

  TWork = class(TInterfacedObject, IWork)
  public
    procedure Run;
  end;

  THolder = class
  private
    FIntf: IWork;
    FObj: TWork;
  public
    procedure Keep(const pW: IWork);
    procedure KeepObj(pW: TWork);
  end;

procedure Consume(const pW: IWork);
procedure Kill(pW: TWork);
function Pass(pW: TWork): TWork;
procedure SameRoutine;
procedure AcrossCalls(pH: THolder);
procedure ThroughReturn;
procedure Unrelated;

implementation

procedure TWork.Run;
begin
end;

procedure THolder.Keep(const pW: IWork);
begin
  FIntf := pW;
end;

procedure THolder.KeepObj(pW: TWork);
begin
  FObj := pW;
end;

procedure Consume(const pW: IWork);
begin
  pW.Run;
end;

procedure Kill(pW: TWork);
begin
  pW.Free;
end;

function Pass(pW: TWork): TWork;
begin
  Result := pW;
end;

procedure SameRoutine;
var
  vObj: TWork;
  vIntf: IWork;
begin
  vObj := TWork.Create;
  vIntf := vObj;
  vIntf.Run;
  vObj.Free;
end;

procedure AcrossCalls(pH: THolder);
var
  vObj: TWork;
begin
  vObj := TWork.Create;
  pH.Keep(vObj);
  Consume(vObj);
  Kill(vObj);
end;

procedure ThroughReturn;
var
  vA, vB: TWork;
begin
  vA := TWork.Create;
  vB := Pass(vA);
  vB.Free;
end;

procedure Unrelated;
var
  vOne, vTwo: TWork;
begin
  vOne := TWork.Create;
  vTwo := TWork.Create;
  vOne.Run;
  vTwo.Free;
  vOne.Free;
end;

end.
