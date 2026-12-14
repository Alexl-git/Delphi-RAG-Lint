unit System.Classes;

interface

type
  TList = class;

  TList = class(TObject)
  public
    function Add(Item: Pointer): Integer;
  end;

  TStringList = class(TObject)
  public
    function Add(var S: string): Integer;
  end;

implementation

function TList.Add(Item: Pointer): Integer;
begin
  Result := 0;
end;

function TStringList.Add(var S: string): Integer;
begin
  Result := 0;
end;

end.