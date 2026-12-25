unit DRagLint.Charts.Overload;

{ 2.8 ASK28: how `ask who-calls` / `what-it-calls` / `path` name ONE routine of an overload set. Overloads share one
  qualified name, so the target takes a selector after it: the parameter types `(Integer, string)` -- `()` for none --
  or a line `@42` / `@File.pas:42` (the declaration line or the implementation line, as the answers print them). }

interface

uses
  DRagLint.Charts.Index;

type
  /// <summary>One routine of an overload set.</summary>
  /// <remarks>A value record.</remarks>
  TOverloadPick = record
    /// <summary>The symbol id in the index.</summary>
    Id: Int64;
    /// <summary>The parameter types in order, joined by ', '; '' for none.</summary>
    Params: string;
    /// <summary>The declaring file.</summary>
    Path: string;
    /// <summary>The declaration line.</summary>
    Line: Integer;
    /// <summary>The implementation line; 0 when the index has none.</summary>
    ImplLine: Integer;
  end;

/// <summary>Splits a typed target into its name and its overload selector.</summary>
/// <param name="pTyped">`Unit.Class.Method`, `Unit.Class.Method(Integer)` or `Unit.Class.Method@42`.</param>
/// <param name="pName">The name; pTyped when there is no selector.</param>
/// <param name="pSelector">From the '(' or '@' on; '' when there is none.</param>
procedure SplitOverloadSelector(const pTyped: string; out pName, pSelector: string);

/// <summary>Every routine that carries exactly one qualified name, by file and line.</summary>
/// <param name="pIndex">The open index.</param>
/// <param name="pQName">The qualified name.</param>
/// <returns>The routines; empty when the name is no routine.</returns>
function OverloadsOf(const pIndex: TChartsIndex; const pQName: string): TArray<TOverloadPick>;

/// <summary>The one routine a selector names.</summary>
/// <param name="pIndex">The open index.</param>
/// <param name="pQName">The qualified name, without the selector.</param>
/// <param name="pSelector">As SplitOverloadSelector returns it; not ''.</param>
/// <returns>The routine.</returns>
/// <exception cref="EChartsQuestion">The name is no routine, or the selector fits none or several; the text lists the
/// choices.</exception>
function PickOverload(const pIndex: TChartsIndex; const pQName, pSelector: string): TOverloadPick;

/// <summary>The sentence that tells how to name one of the routines that share a name.</summary>
/// <param name="pQName">The qualified name.</param>
/// <param name="pPicks">The routines.</param>
/// <returns>'Name one: NAME(types) or NAME@line, ...'.</returns>
function OverloadHint(const pQName: string; const pPicks: TArray<TOverloadPick>): string;

/// <summary>What an answer about one overload of a name has to say.</summary>
/// <param name="pDbPath">The index.</param>
/// <param name="pTyped">The target as typed, with its selector.</param>
/// <param name="pNameCounts">True when the question also counts calls by name alone (who-calls).</param>
/// <returns>'' when the target has no selector or the name has one routine; else the sentence.</returns>
function OverloadNote(const pDbPath, pTyped: string; pNameCounts: Boolean): string;

implementation

uses
  System.SysUtils,
  DRagLint.Charts.Question,
  DRagLint.Charts.Text;

const
  ROUTINE_KINDS = '(''method'', ''procedure'', ''function'', ''constructor'', ''destructor'')';

procedure SplitOverloadSelector(const pTyped: string; out pName, pSelector: string);
begin
  var Cut: Integer:= pTyped.IndexOfAny(['(', '@']);
  if Cut <= 0 then
  begin
    pName:= pTyped;
    pSelector:= '';
    Exit;
  end;
  pName:= pTyped.Substring(0, Cut).Trim;
  pSelector:= pTyped.Substring(Cut).Trim;
end;

{ The parameter types of '(const a, b: Integer; var c): string', in order. An untyped parameter gives ''. }
function ParamTypeList(const pSignature: string): TArray<string>;
begin
  Result:= nil;
  if not pSignature.StartsWith('(') then Exit;
  var Depth: Integer:= 0;
  var Start: Integer:= 2;   // of the parameter being read, 1-based, after the '('
  for var I: Integer:= 1 to pSignature.Length do
  begin
    var C: Char:= pSignature[I];
    if CharInSet(C, ['(', '[']) then Inc(Depth)
    else if CharInSet(C, [')', ']']) then Dec(Depth);
    if (Depth = 0) or ((Depth = 1) and (C = ';')) then
    begin
      var Part: string:= Copy(pSignature, Start, I - Start);
      Start:= I + 1;
      var Colon: Integer:= Part.IndexOf(':');
      var Names: string:= if Colon >= 0 then Part.Substring(0, Colon) else Part;
      var TypeText: string:= '';
      if Colon >= 0 then TypeText:= Part.Substring(Colon + 1).Split(['='])[0].Trim;
      if Names.Trim <> '' then
        for var N: string in Names.Split([',']) do Result:= Result + [TypeText];
      if Depth = 0 then Break;
    end;
  end;
end;

function OverloadsOf(const pIndex: TChartsIndex; const pQName: string): TArray<TOverloadPick>;
begin
  Result:= nil;
  var Rows:= pIndex.Query('SELECT s.id AS id, s.signature AS signature, s.start_line AS line, s.impl_start_line AS impl, ' +
    'f.path AS path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.qualified_name = ''' +
    TChartsIndex.SqlText(pQName) + ''' AND s.kind IN ' + ROUTINE_KINDS + ' ORDER BY f.path, s.start_line');
  try
    for var R in Rows do
    begin
      var Pick:= Default(TOverloadPick);
      Pick.Id:= R.I('id');
      Pick.Params:= string.Join(', ', ParamTypeList(R.S('signature').Trim));
      Pick.Path:= R.S('path');
      Pick.Line:= R.I('line');
      Pick.ImplLine:= if R.S('impl') = '' then 0 else R.I('impl');
      Result:= Result + [Pick];
    end;
  finally
    Rows.Free;
  end;
end;

function Squeeze(const pText: string): string;
begin
  Result:= pText.Replace(' ', '').Replace(';', ',').ToLower;
end;

function Fits(const pPick: TOverloadPick; const pSelector: string): Boolean;
begin
  if pSelector.StartsWith('(') then
    Exit(pSelector.EndsWith(')') and (Squeeze(pSelector) = '(' + Squeeze(pPick.Params) + ')'));
  var Text: string:= pSelector.Substring(1);
  var Colon: Integer:= Text.LastIndexOf(':');
  if (Colon >= 0) and not SameText(Text.Substring(0, Colon), FileNameOf(pPick.Path)) then Exit(False);
  var Line: Integer:= StrToIntDef(Text.Substring(Colon + 1), 0);
  Result:= (Line > 0) and ((Line = pPick.Line) or (Line = pPick.ImplLine));
end;

function OverloadHint(const pQName: string; const pPicks: TArray<TOverloadPick>): string;
begin
  var Parts: TArray<string>:= nil;
  for var P: TOverloadPick in pPicks do
    Parts:= Parts + [Format('%s(%s) or %s@%d', [pQName, P.Params, pQName, P.Line])];
  Result:= 'Name one by its parameter types or its line: ' + string.Join('; ', Parts) + '.';
end;

function PickOverload(const pIndex: TChartsIndex; const pQName, pSelector: string): TOverloadPick;
begin
  var All: TArray<TOverloadPick>:= OverloadsOf(pIndex, pQName);
  if Length(All) = 0 then
    raise EChartsQuestion.CreateFmt('symbol not found: %s (no routine of that name)', [pQName]);
  var Kept: TArray<TOverloadPick>:= nil;
  for var P: TOverloadPick in All do
    if Fits(P, pSelector) then Kept:= Kept + [P];
  if Length(Kept) = 1 then Exit(Kept[0]);
  if Length(Kept) = 0 then
    raise EChartsQuestion.Create(Format('%s%s fits none of the %d routines of that name. ', [pQName, pSelector, Length(All)]) +
      OverloadHint(pQName, All));
  var Where: TArray<string>:= nil;
  for var P: TOverloadPick in Kept do
    Where:= Where + [Format('%s@%s:%d', [pQName, FileNameOf(P.Path), P.Line])];
  raise EChartsQuestion.Create(Format('%s%s fits %d routines; name one with its file: %s.',
    [pQName, pSelector, Length(Kept), string.Join('; ', Where)]));
end;

function OverloadNote(const pDbPath, pTyped: string; pNameCounts: Boolean): string;
begin
  Result:= '';
  var Name, Selector: string;
  SplitOverloadSelector(pTyped, Name, Selector);
  if Selector = '' then Exit;
  var Index:= TChartsIndex.Create(pDbPath);
  try
    var QName: string:= Index.QualifiedTarget(Name, ['method', 'procedure', 'function', 'constructor', 'destructor']);
    var Total: Integer:= Length(OverloadsOf(Index, QName));
    if Total < 2 then Exit;
    var Pick: TOverloadPick:= PickOverload(Index, QName, Selector);
    Result:= Format('%s names %d routines; this answer is for %s(%s) at %s:%d only.',
      [QName, Total, QName, Pick.Params, FileNameOf(Pick.Path), Pick.Line]);
    if pNameCounts then
      Result:= Result + Format(' Calls the index matched by name alone are counted for the name, over all %d.', [Total]);
  finally
    Index.Free;
  end;
end;

end.
