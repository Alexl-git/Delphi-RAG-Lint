unit V167FpF3PreferCase;

{ FP-F3 (1.67): prefer-case stays silent when the compared name is string-typed -- a case statement cannot select on a
  string (MEASURE-ON: 23/36 FP). Without an index only the declared type of a local / parameter is seen; in lint-all the
  index type oracle also sees fields and string constants. }

interface

implementation

const
  K_A = 'a';
  K_B = 'b';
  K_C = 'c';

type
  TVerdict = string[1];

procedure P(Kind: Integer; const S: string; Code: AnsiString; V: TVerdict);
var
  Verdict: string;
  W: WideString;
  N: Byte;
begin
  if S = K_A then
    DoNew
  else if S = K_B then
    DoOpen
  else if S = K_C then
    DoSave;
  if Verdict = K_A then
    DoNew
  else if Verdict = K_B then
    DoOpen
  else if Verdict = K_C then
    DoSave
  else
    DoClose;
  if Code = K_A then
    DoNew
  else if Code = K_B then
    DoOpen
  else if Code = K_C then
    DoSave;
  if W = K_A then
    DoNew
  else if W = K_B then
    DoOpen
  else if W = K_C then
    DoSave;
  if Kind = 1 then
    DoNew
  else if Kind = 2 then
    DoOpen
  else if Kind = 3 then
    DoSave;
  if N = $10 then
    DoNew
  else if N = $20 then
    DoOpen
  else if N = $30 then
    DoSave
  else
    DoClose;
end;

procedure Q(Sender: TObject; D: Double; const R: TRec; K: TKind);
begin
  if Sender = Button1 then
    DoNew
  else if Sender = Button2 then
    DoOpen
  else if Sender = Button3 then
    DoSave;
  if D = 1 then
    DoNew
  else if D = 2 then
    DoOpen
  else if D = 3 then
    DoSave;
  if K = R.First then
    DoNew
  else if K = R.Second then
    DoOpen
  else if K = R.Third then
    DoSave;
  if K = TKind.kA then
    DoNew
  else if K = TKind.kB then
    DoOpen
  else if K = TKind.kC then
    DoSave;
end;

end.
