unit System.Generics.Collections;

/// <summary>Stand-in for the platform library in the claim tests: own declarations, only what the marks need.</summary>

interface

type
  TList<T> = class(TObject)
  private
    function GetItem(Index: Integer): T;
    procedure SetItem(Index: Integer; const Value: T);
  public
    property Items[Index: Integer]: T read GetItem write SetItem; default;
  end;

implementation

function TList<T>.GetItem(Index: Integer): T;
begin
  Result:= Default(T);
end;

procedure TList<T>.SetItem(Index: Integer; const Value: T);
begin
end;

end.