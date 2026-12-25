unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class
  private
    FCount: Integer;
    function ReadCount: Integer;
    procedure StoreCount(const Value: Integer);
  public
    property Count: Integer read ReadCount write StoreCount;
  end;

function TBox.ReadCount: Integer;
begin
  Writeln('read');
  Result:= FCount;
end;

procedure TBox.StoreCount(const Value: Integer);
begin
  Writeln('store');
  FCount:= Value;
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    B.Count:= 5;
    Writeln(B.Count, ' ', B.ReadCount);
  finally
    B.Free;
  end;
end;

end.
