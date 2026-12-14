unit IfThenDccArms;

{ 1.69 INBOX3 (INBOX-ifthen-if-expression-tarray-create): ifthen-to-if-expression stays silent when an
  arm holds a shape dcc64 37.0 cannot type inside an if-expression (E2010, probed 2026-12-13): a
  dynamic-array constructor TArray<T>.Create(..), and a bracket constructor [..] anywhere in the arm
  (bare, in an array concat, or as an argument to a TArray<T> parameter). A line marked FIRE must
  report the rule; every other line must not. }

interface

implementation

type
  TRec = record
    A: Integer;
  end;

function MkRec(N: Integer): TRec;
begin
  Result.A:= N;
end;

function Rows(const R: TArray<TRec>): TRec;
begin
  Result:= R[0];
end;

procedure Run(C: Boolean; var A: TArray<string>; var R, R1: TRec; var S: string; var I: Integer; const L: TArray<Integer>);
begin
  if C then A:= TArray<string>.Create('a') else A:= TArray<string>.Create('b');
  if C then A:= TArray<string>.Create('a') else A:= nil;
  if C then R:= Rows([R1]) else R:= MkRec(2);
  if C then R:= R1 else R:= Rows([R1]);
  if C then A:= A + ['x'] else A:= A;
  if C then A:= ['a'] else A:= ['b'];
  if C then I:= 1 else I:= 2; {FIRE}
  if C then R:= MkRec(1) else R:= MkRec(2); {FIRE}
  if C then I:= L[0] else I:= L[1]; {FIRE}
  if C then S:= Copy(S, 1, 2) else S:= ''; {FIRE}
end;

end.