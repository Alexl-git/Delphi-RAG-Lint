unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class
  private
    Total: Integer;
  public
    procedure Add(Value: Integer);
  end;

procedure TBox.Add(Value: Integer);
begin
  Total:= Total + Value;
  Self.Total:= Self.Total * 2;
  Writeln('Total ', Total);
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    B.Add(0);
    B.Add(-5);
  finally
    B.Free;
  end;
end;

end.
