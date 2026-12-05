unit V167Tails167PreferCaseVar;

{ TAILS167 (1.67): prefer-case stays silent when a constant side of the chain is a VARIABLE the source
  declares (a local, a parameter, an inline var) -- a case label must be a constant, so the chain is no
  case statement (FP-F3 residual: Node.Symbol = DefProc with DefProc a local variable). Constants and
  enum values still report. }

interface

implementation

type
  TKind = (kA, kB, kC);

const
  C_ONE = 1;
  C_TWO = 2;
  C_THREE = 3;

var
  GTarget: Integer;

procedure P(Sym: Integer; ParamProc: Integer; K: TKind);
var
  DefProc, UseProc, SetProc: Integer;
begin
  if Sym = DefProc then
    DoDef
  else if Sym = UseProc then
    DoUse
  else if Sym = SetProc then
    DoSet;
  if Sym = C_ONE then
    DoDef
  else if Sym = ParamProc then
    DoUse
  else if Sym = C_THREE then
    DoSet;
  if Sym = C_ONE then
    DoDef
  else if Sym = C_TWO then
    DoUse
  else if Sym = GTarget then
    DoSet;
  if Sym = C_ONE then
    DoDef
  else if Sym = C_TWO then
    DoUse
  else if Sym = C_THREE then
    DoSet;
  if K = kA then
    DoDef
  else if K = kB then
    DoUse
  else if K = kC then
    DoSet;
end;

procedure Q(Sym: Integer);
begin
  var Inl: Integer := 5;
  if Sym = C_ONE then
    DoDef
  else if Sym = C_TWO then
    DoUse
  else if Sym = Inl then
    DoSet
  else
    DoNone;
end;

end.