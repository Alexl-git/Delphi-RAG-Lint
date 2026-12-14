unit LibGen;

interface

type
  TLibList<T> = class
  private
    FItems: array of T;
    function GetItem(Index: Integer): T;
  public
    property Items[Index: Integer]: T read GetItem; default;
  end;

  TLibComponent = class
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;

  TLibOwner = class
  private
    function GetComp(Index: Integer): TLibComponent;
  public
    property Components[Index: Integer]: TLibComponent read GetComp;
  end;

implementation

function TLibList<T>.GetItem(Index: Integer): T;
begin
  Result := FItems[Index];
end;

function TLibOwner.GetComp(Index: Integer): TLibComponent;
begin
  Result := nil;
end;

end.
