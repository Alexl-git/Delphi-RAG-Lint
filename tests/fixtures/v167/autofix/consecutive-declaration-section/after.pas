unit RcfUnit;

{ consecutive-declaration-section autofix: every second section keyword stands alone on its line }

interface

procedure RunAll;

implementation

type
  TPair = class
  private
    FA: Integer;
    FB: Integer;
  public
    function Sum: Integer;
  end;

  TAlias = Integer;
  TOther = Int64;

var
  GA: TAlias;
  GB: TOther;

const
  C1 = 1;
  C2 = 2;

function TPair.Sum: Integer;
begin
  Result := FA + FB;
end;

procedure RunAll;
var
  L1: Integer;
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