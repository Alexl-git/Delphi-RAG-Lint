unit Sections;

{ consecutive-declaration-section fixture (PLAN-RULES-167 F3.1). Expected findings: see retired runner run_v167_RCF3 }

interface

type
  TBad = class
  private
    FA: Integer;
  private
    FB: Integer;
  public
    procedure Run;
  end;

  TNear = class
  private
    FC: Integer;
  strict private
    FD: Integer;
  protected
    FE: Integer;
  // keep apart
  protected
    FF: Integer;
  public
    class var X1: Integer;
    class var X2: Integer;
  end;

var
  a: Integer;
var
  b: Integer;
threadvar
  t: Integer;

const
  C1 = 1;
resourcestring
  S1 = 'x';

const
  C2 = 2; // keep apart
const
  C3 = 3;

var
  c: Integer;
{$IFDEF NEVER_DEFINED_RCF3}
const
  K1 = 1;
{$ENDIF}
var
  e: Integer;

type
  TX = Integer;
type
  TY = Integer;

implementation

procedure TBad.Run;
var
  L1: Integer;
var
  L2: Integer;
begin
  L1 := 1;
  L2 := L1;
  FA := L2;
  FB := FA;
end;

end.
