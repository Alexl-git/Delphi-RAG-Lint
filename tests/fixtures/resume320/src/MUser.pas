unit MUser;

interface

uses
  AChild, DHelp, ZBase;

procedure Run(pBase: TZBase);
function Same(pRec: TZRec): Integer;

implementation

procedure Run(pBase: TZBase);
var
  C: TAChild;
begin
  C:= TAChild.Create;
  try
    C.Load;
    if C.Total > 0 then
      pBase.Describe;
    C.Caption:= 'user';
  finally
    C.Free;
  end;
end;

function Same(pRec: TZRec): Integer;
begin
  Result:= pRec.Doubled;
end;

end.
