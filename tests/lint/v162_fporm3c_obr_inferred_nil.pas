unit v162_fporm3c_obr_inferred_nil;

{ v162 FP-ORM3C (ORM3 CLIENT uAutoTest.pas:1729, `CADVM:= nil` after
  `var CADVM:= BlueprintCADImport_ViewModelCreateClass(..)`, a function that
  returns an INTERFACE): an inline variable whose type is INFERRED carries no
  declared type, so the interface-release exemption of overwrite-before-read
  had nothing to read and the release was reported as a dead store.

  Positive controls: a nil store to a DECLARED class local, and a non-nil
  store to an inferred local, are still dead stores and still fire. }

interface

type
  IThing = interface
    procedure Run;
  end;

function MakeThing: IThing;
procedure DropsInferredInterface;
procedure ControlDeclaredClass;
procedure ControlInferredValue;

implementation

function MakeThing: IThing;
begin
  Result:= nil;
end;

procedure DropsInferredInterface;
begin
  var Thing:= MakeThing;
  if Thing = nil then Exit;
  Thing.Run;
  Thing:= nil;  // OBR-SILENT-1: the release of an inferred interface
end;

procedure ControlDeclaredClass;
var
  Obj: TObject;
begin
  Obj:= TObject.Create;
  try
    if Obj.ClassName = '' then Exit;
  finally
    Obj.Free;
  end;
  Obj:= nil;  // OBR-FIRE-1: a class reference has no refcount
end;

procedure ControlInferredValue;
begin
  var N:= Length('abc');
  if N > 5 then Exit;
  N:= 7;  // OBR-FIRE-2: a value store nobody reads
end;

end.
