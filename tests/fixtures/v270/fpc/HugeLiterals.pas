unit HugeLiterals;

{ Integer literals at the ends of their type. A rule that calculates with such a value must neither raise nor wrap round:
  a line marked FIRE reports the named rule, a line marked NEAR-MISS does not. }

interface

uses
  FireDAC.Comp.Client;

type
  TAccess = (acRead = 1, acWrite = 2, acLast = $7FFFFFFF);  // FIRE enum-explicit-values-no-rtti
  TSignedKind = (skLowest = -2147483648, skMinusOne = -1, skNone);  // FIRE enum-explicit-values-no-rtti
  TMask = (mkNone = 0, mkAll = $FFFFFFFF, mkMore);  // FIRE enum-explicit-values-no-rtti
  THuge = (hgFirst, hgTop = $8000000000000000, hgNext);  // FIRE enum-explicit-values-no-rtti
  TNatural = (naZero = 0, naOne = 1, naTwo);  // NEAR-MISS
  TCode = type Integer;  // NEAR-MISS: the three constants are one value
  TStep = type Integer;  // FIRE const-group-enum

const
  Code_A: TCode = 2147483647;
  Code_B: TCode = 2147483647;
  Code_C: TCode = 2147483647;
  Step_A: TStep = 2147483645;
  Step_B: TStep = 2147483646;
  Step_C: TStep = 2147483647;

procedure FillAll(AQuery: TFDQuery);
procedure FillFew(AQuery: TFDQuery);
function CountUp: Int64;

implementation

procedure FillAll(AQuery: TFDQuery);
var
  I: Integer;
begin
  for I:= -1 to 2147483647 do
  begin
    AQuery.SQL.Text:= 'select ID from PARTS where ID = :ID';
    AQuery.Open;  // FIRE query-in-loop
  end;
end;

procedure FillFew(AQuery: TFDQuery);
var
  I: Integer;
begin
  for I:= 2147483645 to 2147483647 do
  begin
    AQuery.SQL.Text:= 'select ID from PARTS where ID = :ID';
    AQuery.Open;  // NEAR-MISS: three passes
  end;
end;

function CountUp: Int64;
var
  I, Row: Int64;
  Big: array[-1..2147483646] of Byte;  // FIRE large-stack-local
begin
  Result:= SizeOf(Big);
  Row:= 9223372036854775807;
  for I:= -9223372036854775808 to 9 do
  begin
    Inc(Row);  // FIRE hand-kept-loop-counter
    Result:= Result + Row;
  end;
end;

end.
