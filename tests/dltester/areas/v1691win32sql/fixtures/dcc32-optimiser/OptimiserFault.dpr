program OptimiserFault;

{ dcc32 of Delphi 13.2 with optimiser: TP.Go ends with an access violation. Without optimiser, and with dcc64, it writes 'ok 121'.
  The statement is 'Known:= Known or .. and ..' in a for-in loop with a second for-in behind it; written as 'if .. then Known:= True' it is right.
  This is why the Win32 products are built with -$O-. The test OptimiserFaultIsStillThere compiles this program both ways: when it is red, the
  compiler has been repaired, and the switch can go. Do not tidy the program: leave out one of the loops and the fault is gone. }

{$APPTYPE CONSOLE}
uses System.SysUtils, System.StrUtils, System.Math, System.Types, System.Generics.Collections;
type
  TSpan = record Path: string; Line, Start, Count: Integer; ConstName: string; end;
  TRow = record Name, Kind, Text: string; Line: Integer; end;
  TUnitX = class function Lits(const S: string): TArray<TSpan>; end;
  TFormX = class Path: string; Rows: TArray<TRow>; end;
  TReq = record Source: string; Fonts: TArray<string>; ToFont: string; end;
  TP = class
    FReq: TReq; FUnits: TObjectList<TUnitX>; FSpanOf: TList<TSpan>; FForms: TObjectList<TFormX>; N: Integer;
    procedure Open(const P: string; L: Integer; const W, Y: string);
    procedure Go;
  end;
function TUnitX.Lits(const S: string): TArray<TSpan>; begin SetLength(Result, 2); Result[0].Path:= 'a' + S; Result[1].Path:= 'b' + S; Result[1].Start:= 5; end;
procedure TP.Open(const P: string; L: Integer; const W, Y: string); begin Inc(N, Length(P) + L + Length(W) + Length(Y)); end;
procedure TP.Go;
begin
  for var U in FUnits do
    for var Font in FReq.Fonts do
      for var Found in U.Lits(Font) do
      begin
        var Known:= False;
        for var Span in FSpanOf do
          Known:= Known or SameText(Span.Path, Found.Path) and InRange(Found.Start, Span.Start, Span.Start + Span.Count - 1);
        if not Known then Open(Found.Path, Found.Line, Font, 'why');
      end;
  for var Form in FForms do
    for var Row in Form.Rows do
      if (Row.Kind = 'string') and MatchStr(Row.Text, FReq.Fonts) and not EndsText('FontName', Row.Name) and not EndsText('Font.Name', Row.Name) then
        Open(Form.Path, Row.Line, Row.Name, 'why');
end;
begin
  var P:= TP.Create; P.FReq.Fonts:= ['Tahoma', 'Segoe UI']; P.FUnits:= TObjectList<TUnitX>.Create; P.FUnits.Add(TUnitX.Create); P.FUnits.Add(TUnitX.Create);
  P.FSpanOf:= TList<TSpan>.Create; var S:= Default(TSpan); S.Path:= 'aTahoma'; S.Count:= 3; P.FSpanOf.Add(S); S.Path:= 'c'; P.FSpanOf.Add(S);
  P.FForms:= TObjectList<TFormX>.Create; var F:= TFormX.Create; F.Path:= 'f.dfm'; SetLength(F.Rows, 2); F.Rows[0].Kind:= 'string'; F.Rows[0].Text:= 'Tahoma'; F.Rows[0].Name:= 'X'; F.Rows[1].Kind:= 'string'; F.Rows[1].Text:= 'q'; P.FForms.Add(F);
  try P.Go; Writeln('ok ', P.N); except on E: Exception do Writeln('FAIL ', E.Message); end;
end.