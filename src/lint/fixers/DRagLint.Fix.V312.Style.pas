unit DRagLint.Fix.V312.Style;

{ STYLEFIX312 -- `lint --fix` for two existing rules.

    explicit-default-property-reference
        `X.Items[I]` -> `X[I]`: the text between the end of X and the bracket goes. DECLINED: a comment or a line break in
        that text, and a place where `X[I]` is known to mean something else (DefaultIndexVerdict = svOther).
    negated-condition-with-else
        `if not C then A else B` -> `if C then B else A` (DRagLint.V312.SwapBranches). All findings of a file are planned
        together: statements inside one another, or on one row, become one text, whose rows are shared out among the
        findings, tied by one AtomGroup. A double `not` only goes, the branches stay.

  Whether a place is certain is asked before, in DRagLint.Lint.FixProof (DRagLint.V312.StyleProof).
  Self-registering from the initialization section; nothing uses this unit. }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  , System.Math
  , System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.Core.DelphiName
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Encoding
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Refactor.TextEdit
  , DRagLint.Lint.Autofix
  , DRagLint.Lint.FixProof
  , DRagLint.V312.StyleProof
  , DRagLint.V312.SwapBranches
  ;

const
  RULE_DEFAULT_PROPERTY  = 'explicit-default-property-reference';
  RULE_NEGATED_CONDITION = 'negated-condition-with-else';

{ ---- X.Items[I] ---- }

function FixDefaultProperty(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  P: TProof   ;
  E: TTextEdit;
begin
  Result:= nil;
  if AutofixStore = nil then Exit;   { an editor buffer: nothing tells what X is }
  if not InRange(AFinding.StartLine, 1, ALines.Count) or not P.Open(AFinding.FilePath) then Exit;
  if DefaultIndexVerdict(P, AFinding) = svOther then Exit(RefuseFix(AFinding, P.Why));
  var Receiver: TTSNode:= NodeOfFinding(P, AFinding, 'identifier').Parent.ChildByField('lhs');
  var Line: string:= ALines[AFinding.StartLine - 1];
  var From: Integer:= TAstParseCache.CharCol(AFinding.FilePath, Receiver.EndPoint);
  var Open: Integer:= Pos('[', Line, AFinding.StartCol);
  if (Integer(Receiver.EndPoint.Row) + 1 <> AFinding.StartLine) or (Open = 0) then Exit(RefuseFix(AFinding, 'the access goes over a line break'));
  if not TNameRegEx.IsMatch(Copy(Line, From, Open - From), '^\s*\.\s*&?\w+\s*$') then Exit(RefuseFix(AFinding, 'a comment stands in the access'));
  E:= Default(TTextEdit);
  E.FilePath  := AFinding.FilePath;
  E.Kind      := tekReplaceInLine;
  E.Line      := AFinding.StartLine;
  E.Col       := From;
  E.EndCol    := Open;
  E.ExpectText:= Copy(Line, From, Open - From);
  Result:= [E];
end;

{ ---- if not C then A else B ---- }

type
  { one finding with its statement }
  TNegated = record
    Finding: TLintFinding;
    Stmt   : TTSNode     ;
  end;

{ The rows AFirst..ALast of the file as ANew, one edit for each of the findings AFrom..ATo that starts on a row of its own. }
function SharedEdits(const AItems: TArray<TNegated>; AFrom, ATo, AFirst, ALast: Integer; const ANew: TArray<string>; ALines: TStrings): TArray<TTextEdit>;
begin
  Result:= nil;
  for var I: Integer:= AFrom to ATo do
  begin
    var Row: Integer:= Integer(AItems[I].Stmt.StartPoint.Row);
    if (I > AFrom) and (Integer(AItems[I - 1].Stmt.StartPoint.Row) = Row) then Continue;  { one owner for the row }
    var Next: Integer:= ALast + 1;
    for var K: Integer:= ATo downto I + 1 do
      if Integer(AItems[K].Stmt.StartPoint.Row) > Row then Next:= Integer(AItems[K].Stmt.StartPoint.Row);
    var E: TTextEdit:= Default(TTextEdit);
    E.FilePath  := AItems[I].Finding.FilePath;
    E.Kind      := tekReplaceLines;
    E.Line      := Row + 1;
    E.EndLine   := Next;
    E.ExpectText:= ALines[Row];
    var Count: Integer:= if Next > ALast then Length(ANew) - (Row - AFirst) else Next - Row;
    E.Text      := string.Join(#13#10, Copy(ANew, Row - AFirst, Count));
    E.Owner     := FixOwnerKey(AItems[I].Finding);
    E.AtomGroup := FixOwnerKey(AItems[AFrom].Finding) + '|swap';
    E.MarkSeen(ALines);
    Result:= Result + [E];
  end;
end;

function FixNegatedConditions(const APath: string; const AFindings: TArray<TLintFinding>; out AFixed: Integer): TArray<TTextEdit>;
var
  P    : TProof          ;
  Items: TArray<TNegated>;
begin
  Result:= nil;
  AFixed:= 0;
  if not P.Open(APath) then Exit;
  var Lines: TStringList:= TStringList.Create;
  var Found: TList<TNegated>:= TList<TNegated>.Create;
  var Swap: TBranchSwap:= nil;
  try
    TSourceFile.LoadLines(Lines, APath);
    Swap:= TBranchSwap.Create(APath, Lines);
    for var F: TLintFinding in AFindings do
      if SameText(F.RuleId, RULE_NEGATED_CONDITION) and SameText(F.FilePath, APath) then
      begin
        var One: TNegated;
        One.Finding:= F;
        One.Stmt   := NodeOfFinding(P, F, 'ifElse');
        if One.Stmt.IsNull then NoteFixRefused(F, 'the statement is not readable') else Found.Add(One);
      end;
    Items:= Found.ToArray;
    TArray.Sort<TNegated>(Items, TComparer<TNegated>.Construct(
      function(const L, R: TNegated): Integer
      begin
        Result:= Integer(L.Stmt.StartByte) - Integer(R.Stmt.StartByte);
      end));
    Found.Clear;
    for var One: TNegated in Items do
    begin
      var Why: string:= Swap.WhyNot(One.Stmt);
      if Why <> '' then
      begin
        NoteFixRefused(One.Finding, Why);
        Continue;
      end;
      Swap.Add(One.Stmt);
      Found.Add(One);
    end;
    Items:= Found.ToArray;
    AFixed:= Length(Items);

    var I: Integer:= 0;
    while I <= High(Items) do
    begin
      { the statements whose rows meet are one text }
      var First: Integer:= Integer(Items[I].Stmt.StartPoint.Row);
      var Last: Integer:= Integer(Items[I].Stmt.EndPoint.Row);
      var K: Integer:= I;
      while (K < High(Items)) and (Integer(Items[K + 1].Stmt.StartPoint.Row) <= Last) do
      begin
        Inc(K);
        Last:= Max(Last, Integer(Items[K].Stmt.EndPoint.Row));
      end;
      Result:= Result + SharedEdits(Items, I, K, First, Last, Swap.Rows(First, Last), Lines);
      I:= K + 1;
    end;
  finally
    Swap.Free;
    Found.Free;
    Lines.Free;
  end;
end;

initialization
  RegisterFixer(RULE_DEFAULT_PROPERTY, FixDefaultProperty);
  RegisterFileFixer(RULE_NEGATED_CONDITION, FixNegatedConditions);

end.
