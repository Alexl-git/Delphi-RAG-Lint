unit E4Leaf;

interface

uses
  E4Lib, E4Mid;

type
  TE4Leaf = class(TE4Mid)
  public
    function ReadAll: Integer;
  end;

  TE4Direct = class(TLibBase)
  public
    function ReadLib: Integer;
  end;

implementation

function TE4Leaf.ReadAll: Integer;
begin
  Result := FMid;
  Result := Result + FLibField;
  Result := Result + Tag;
  FMid := 1;
  LibProc;
  Tag := 7;
end;

function TE4Direct.ReadLib: Integer;
var
  O: TLibBase;
begin
  O := nil;
  O.Tag := 5;
  O.FLibField := 6;
  Result := O.Tag;
  Result := FLibField + Tag;
  Tag := 2;
  FLibField := 3;
  Self.Tag := 4;
  Self.LibGlobal := 8;
end;

end.