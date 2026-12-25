unit uLibRec;

interface

type
  TLibContext = record
    Count: Integer;
    function Open(AMode: Integer): Integer;
  end;
  Vector<T> = record
  private
    FData: TArray<T>;
  public
    function Count: Integer;
  end;

implementation

function TLibContext.Open(AMode: Integer): Integer;
begin
  Count:= AMode;
  Result:= Count;
end;

function Vector<T>.Count: Integer;
begin
  Result:= Length(FData);
end;

end.