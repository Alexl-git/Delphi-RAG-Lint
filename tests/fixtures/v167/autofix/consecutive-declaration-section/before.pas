unit RcfUnit;

{ consecutive-declaration-section autofix: every second section keyword stands alone on its line }

interface

procedure RunAll;

implementation

type
  TPair = class
  private
    FA: Integer;
  private
    FB: Integer;
  public
    function Sum: Integer;
  end;

type
  TAlias = Integer;
type
  TOther = Int64;

var
  GA: TAlias;
var
  GB: TOther;

const
  C1 = 1;
const
  C2 = 2;

function TPair.Sum: Integer;
begin
  Result := FA + FB;
end;

procedure RunAll;
var
  L1: Integer;
var
  L2: Integer;
  P: TPair;
begin
  L1 := C1;
  L2 := C2;
  GA := L1;
  GB := L2;
  P := TPair.Create;
  try
    Writeln(P.Sum + GA + GB);
  finally
    P.Free;
  end;
end;

end.