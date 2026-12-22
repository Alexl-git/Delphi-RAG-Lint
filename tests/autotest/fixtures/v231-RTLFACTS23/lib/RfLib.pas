unit RfLib;

{ Library side of DLTester DLT.V231rtlfacts23.LibFacts. Indexed twice: --deep (its routines
  carry usage refs, so their verdicts are proofs) and --shallow (calls only, so they prove nothing). }

interface

type
  TRfBase = class
  public
    function V: Integer; virtual;
  end;

var
  GRfCount: Integer;

function PureLen(const S: string): Integer;
procedure BumpRf;
function ViaVirt(AObj: TRfBase): Integer;

implementation

function TRfBase.V: Integer;
begin
  Result := 1;
end;

function PureLen(const S: string): Integer;
begin
  Result := Length(S) * 2;
end;

procedure BumpRf;
begin
  GRfCount := GRfCount + 1;
end;

function ViaVirt(AObj: TRfBase): Integer;
begin
  Result := AObj.V();
end;

end.