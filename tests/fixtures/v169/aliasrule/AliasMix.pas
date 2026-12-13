unit AliasMix;
{ READ169-ALIAS fixture for interface-object-mixing-across-routines (DLTester area v169aliasrule).
  A line marked FIRE must report the rule, a line marked NEAR-MISS must stay silent; no other line may report. }

interface

type
  IWork = interface
    ['{0C6E8E1A-5B7D-4F0B-9A61-3D2C1B0A9F81}']
    procedure Run;
  end;

  TWork = class(TInterfacedObject, IWork)
  public
    procedure Run;
    procedure Register;
  end;

  { implements IWork without reference counting: mixing is harmless }
  TNoRef = class(TObject, IWork)
  protected
    function QueryInterface(const IID: TGUID; out Obj): HResult; stdcall;
    function _AddRef: Integer; stdcall;
    function _Release: Integer; stdcall;
  public
    procedure Run;
  end;

  THolder = class
  private
    FIntf: IWork;
    FObj: TObject;
  public
    procedure Keep(const pW: IWork);
    procedure KeepObj(pW: TObject);
  end;

procedure Consume(const pW: IWork);
procedure Kill(pW: TObject);
procedure StoredThenFreed(pH: THolder);
procedure TempThenFreed;
procedure AssignedThenKilled;
procedure SameRoutineOnly;
procedure NotCounted(pH: THolder);
procedure TwoInstances(pH: THolder);
procedure ObjectStoreOnly(pH: THolder);
procedure SelfEscapeOnly;

var
  GWorks: TList;

implementation

procedure TWork.Run;
begin
end;

procedure TWork.Register;
begin
  GWorks.Add(Self);
end;

function TNoRef.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if GetInterface(IID, Obj) then Result := 0 else Result := E_NOINTERFACE;
end;

function TNoRef._AddRef: Integer;
begin
  Result := -1;
end;

function TNoRef._Release: Integer;
begin
  Result := -1;
end;

procedure TNoRef.Run;
begin
end;

procedure THolder.Keep(const pW: IWork);
begin
  FIntf := pW;
end;

procedure THolder.KeepObj(pW: TObject);
begin
  FObj := pW;
end;

procedure Consume(const pW: IWork);
begin
  pW.Run;
end;

procedure Kill(pW: TObject);
begin
  pW.Free;
end;

procedure StoredThenFreed(pH: THolder);
var
  vObj: TWork;
begin
  vObj := TWork.Create;
  pH.Keep(vObj);
  Kill(vObj); // FIRE interface-object-mixing-across-routines
end;

procedure TempThenFreed;
var
  vObj: TWork;
begin
  vObj := TWork.Create;
  Consume(vObj);
  vObj.Free; // FIRE interface-object-mixing-across-routines
end;

procedure AssignedThenKilled;
var
  vObj: TWork;
  vIntf: IWork;
begin
  vObj := TWork.Create;
  vIntf := vObj;
  vIntf.Run;
  Kill(vObj); // FIRE interface-object-mixing-across-routines
end;

procedure SameRoutineOnly;
var
  vObj: TWork;
  vIntf: IWork;
begin
  vObj := TWork.Create;
  vIntf := vObj;
  vIntf.Run;
  vObj.Free; // NEAR-MISS: both sides in this routine -- interface-object-mixing's slice
end;

procedure NotCounted(pH: THolder);
var
  vObj: TNoRef;
begin
  vObj := TNoRef.Create;
  pH.Keep(vObj);
  Kill(vObj); // NEAR-MISS: TNoRef does not count references
end;

procedure TwoInstances(pH: THolder);
var
  vA, vB: TWork;
begin
  vA := TWork.Create;
  vB := TWork.Create;
  pH.Keep(vA);
  Kill(vB); // NEAR-MISS: a different instance is freed
end;

procedure ObjectStoreOnly(pH: THolder);
var
  vObj: TWork;
begin
  vObj := TWork.Create;
  pH.KeepObj(vObj);
  Kill(vObj); // NEAR-MISS: stored as an object, never as an interface
end;

procedure SelfEscapeOnly;
var
  vObj: TWork;
begin
  vObj := TWork.Create;
  vObj.Register;
  vObj.Free; // NEAR-MISS: Register lets Self escape (EXT169-ALIAS2 'escapes'), no interface reference
end;

end.
