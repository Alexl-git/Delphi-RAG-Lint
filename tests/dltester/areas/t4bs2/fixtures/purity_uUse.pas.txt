unit uUse;

interface

procedure SetQualified;
procedure SetBare;
function ReadQualified: Boolean;
procedure SetField;

implementation

uses uVars;

procedure SetQualified;
begin
  uVars.GFlag := True;
end;

procedure SetBare;
begin
  GFlag := True;
end;

function ReadQualified: Boolean;
begin
  Result := uVars.GFlag;
end;

procedure SetField;
var
  Obj: TBox;
begin
  Obj := TBox.Create;
  try
    Obj.FField := 1;
  finally
    Obj.Free;
  end;
end;

end.
