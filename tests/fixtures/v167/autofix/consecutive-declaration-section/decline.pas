unit RcfUnit;

{ consecutive-declaration-section autofix DECLINES every finding here (each still fires):
  - the keyword shares its line with a declaration (var GB);
  - a method in the first section, a field in the second (merged: "field after method" does not compile);
  - (1.70 SMALLROWS) TNest / TCls below: the first section ends with a nested type section / a class var,
    so the second keyword ENDS it; that pair is no longer reported at all (5 -> 3 findings);
  - the second type section declares a name the first one already uses (PStamp = ^TDateTime would rebind) }

interface

procedure RunAll;

implementation

type
  TMix = class
  private
    procedure P;
  private
    FX: Integer;
  end;

  TNest = class
  private
    type TInner = Integer;
  private
    FY: TInner;
  end;

  TCls = class
  private
    class var FZ: Integer;
  private
    FW: Integer;
  end;

var
  GA: Integer;
var GB: Integer;

type
  PStamp = ^TDateTime;
type
  TDateTime = Int64;

procedure TMix.P;
begin
  FX := 1;
end;

procedure RunAll;
var
  S: PStamp;
  D: TDateTime;
  M: TMix;
begin
  S := nil;
  D := 0;
  GA := 1;
  GB := 2;
  M := TMix.Create;
  try
    M.P;
    Writeln(GA + GB + D + Ord(S = nil));
  finally
    M.Free;
  end;
end;

end.