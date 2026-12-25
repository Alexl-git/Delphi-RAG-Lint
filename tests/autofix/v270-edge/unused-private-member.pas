unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TRow = record
  private
    FPad: Integer;
  public
    Id: Integer;
  end;

  TBox = class
  private
    FUnused: Integer;
  public
    Id: Integer;
  end;

procedure Run;
var
  B: TBox;
begin
  Writeln(SizeOf(TRow));
  B:= TBox.Create;
  try
    Writeln(B.Id);
  finally
    B.Free;
  end;
end;

end.
