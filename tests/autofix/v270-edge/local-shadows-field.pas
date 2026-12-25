unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class
  private
    Count: Integer;
  public
    procedure Show;
  end;

procedure TBox.Show;
var
  Count: Integer;
begin
  Count:= 5;
  Self.Count:= Self.Count + Count;
  Writeln(Count, ' ', Self.Count);
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    B.Show;
    B.Show;
  finally
    B.Free;
  end;
end;

end.
