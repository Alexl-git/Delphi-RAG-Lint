unit uHc;
{ EXT169 HARDCAST-TYPE fixture (CONTRACT.txt row HARDCAST-TYPE). Line numbers pinned by
  tests\autotest\run_v169_EXT_HARDCAST_TYPE.ps1 -- edit both together. }

interface

uses
  uHcTypes;

type
  TShape = class
  public
    Name: string;
  end;
  PInt = ^Integer;

procedure Use(pObj: TObject; pP: Pointer);

implementation

procedure Use(pObj: TObject; pP: Pointer);
type
  TLocal = class(TShape);
var
  vS: TShape;
  vI: Integer;
begin
  vS := TShape(pObj);
  Writeln(TShape(pObj).Name);
  vI := PInt(pP)^;
  Writeln(TOther(pObj).Tag);
  Writeln(TLocal(pObj).Name);
  Writeln(vS.Name, vI);
end;

end.