unit DLT.T5as5.Returns;

/// <summary>Twin of tests\autodoc\run_doc_p3_returns.ps1: the managed &lt;returns&gt; / Calls: text `document --apply` writes for
/// tests\autodoc\fixtures\docp3\returns.pas (mutation suppresses, incomplete capture is not emitted, block keyword ends the RHS,
/// nested routines keep their own Result, procedural types do not swallow a body, not-code is not a mutation, member assignment is
/// not a return, hover agrees with autodoc, apply is idempotent) plus three scenarios that doctor impl_start_line of the index
/// (span one line early, span inside another routine, span inside a same-named sibling) and read hover / autodoc back.</summary>
/// <remarks>153 checks -> 153 tests (one per Check call of a green runner run; ids are the runner's names with the interpolated
/// numbers moved into the detail text). Every engine call is a spawned lane engine; the runner's DlSqlite UPDATEs are FireDAC
/// statements on the scratch DB (the engine's own SQLite driver; the DB is closed again before the next engine call). The
/// runner has no conditional checks, so nothing is recorded as "not reached" except when a step throws. The runner's cwd
/// C:\TEMP is a scratch subfolder here. Not blocked: no python, the runner's "python" is a comment. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_doc_p3_returns.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5ReturnsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the four scenarios once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure ReturnsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T5as5.Common;

const
  ASCII_MAX = 126;
  CONTROL_OBSERVED = 19;
  MIN_CALLS_LINES = 8;
  DEFAULT_FIELDS = 6;
  FIXTURE = 'tests\autodoc\fixtures\docp3\returns.pas';
  TYPE_ONLY = '<returns><!-- drag-lint:auto type -->';
  INTF = ' resolved to an interface declaration line';

  ID_TWICE_IDX = 'PRECONDITION: the nested routine Twice IS indexed, with an impl span of its own';
  ID_TWICE_IN = 'PRECONDITION: Twice''s span lies INSIDE LocalHost''s, so a mask failure would still surface';
  ID_ML_PRE = 'PRECONDITION: MultiLineRhs''s RHS spans TWO physical lines inside its indexed span (no '';'' on the first, one on the second)';
  ID_OL_PRE = 'PRECONDITION: OneLiner''s Result assignment is followed by ''end'' BEFORE the line''s first '';''';
  ID_NC_PRE = 'PRECONDITION: NestedCallRhs''s RHS is ONE physical line, nested, with a space after the open paren, ending in '';''';
  ID_DC_PRE = 'PRECONDITION: DefaultCfg assigns all SIX Result.<Field> members inside its indexed span';
  ID_IP_PRE = 'PRECONDITION: InlineProcVar declares a PARAMETERISED PROCEDURAL-TYPE local (the ''function'' keyword, no body) inside its indexed span';
  ID_SN_TWO = 'PRECONDITION (same-name): the index holds TWO DISTINCT qualified names whose SIMPLE name is both `Same`';
  ID_SN_ADJ = 'PRECONDITION (same-name): TAlpha.Same immediately precedes TBeta.Same, and the line above TAlpha.Same''s header is BLANK';
  ID_CTRL19 = 'CONTROL: exactly NINETEEN ///-prefixed "Observed:" lines in the applied file';
  ID_ML_NONE = 'CAPTURE: MultiLineRhs emits NO Observed: (its RHS does not end on its line)';
  ID_ML_TYPE = 'CAPTURE: MultiLineRhs emits a TYPE-ONLY <returns> (no partial mined claim)';
  ID_UNBAL = 'CAPTURE: no <returns> anywhere ships the unbalanced fragment "(A &gt; 0) and"';
  ID_OL_EXACT = 'CAPTURE: OneLiner renders exactly "A * 3" -- the block keyword ends the RHS';
  ID_OL_LEAK = 'CAPTURE: OneLiner''s <returns> LINE leaks no raw block syntax ("end", "else", a second "Result :=")';
  ID_NEST_ANON = 'NESTED: AnonHost renders exactly its OWN return, "F(ACfg) + 1"';
  ID_NEST_LOCAL = 'NESTED: LocalHost renders exactly its OWN return, "Twice(A) + 1"';
  ID_GUARD_IP = 'GUARD: InlineProcVar''s procedural-type local did not swallow its body -- it still renders "F(A) + 9"';
  ID_GUARD_PL = 'GUARD: ParamlessProcVar''s PARAMETERLESS procedural-type var did not swallow its body -- it still renders "F() + A"';
  ID_GUARD_LT = 'GUARD: LocalProcTypeDecl''s local procedural TYPE did not swallow its body -- it still renders "G() + A"';
  ID_CALLS_ANON = 'CALLS: AnonHost''s anonymous method is not a callee -- its Calls: line is exactly "F"';
  ID_CALLS_IP = 'CALLS: InlineProcVar''s procedural-type declaration is not a callee -- its Calls: line is exactly "F"';
  ID_CALLS_ANY = 'CALLS: the applied file renders Calls: lines at all (the bound for the absence below)';
  ID_CALLS_KW = 'CALLS: no Calls: line in the file names a ROUTINE KEYWORD as a callee (K24)';
  ID_NC_INC = 'NOT-CODE: BraceCommentInc renders "A + 100" -- an Inc(Result) parked in a {...} comment mutates nothing';
  ID_NC_PAREN = 'NOT-CODE: ParenStarSetLength renders "''p'' + IntToStr(A)" -- a SetLength(Result, ..) in a (*..*) comment mutates nothing';
  ID_NC_STR = 'NOT-CODE: StrLiteralResult renders the WHOLE Format call -- "Result := Result + 1" inside a literal is prose, not a mutation';
  ID_NC_SELF = 'NOT-CODE: BraceCommentSelfRef names its real return A + 200 and NOTHING from the comment (K23, closed)';
  ID_NC_SELF_BLK = 'NOT-CODE: BraceCommentSelfRef''s block exists and carries NO "Result + 1" from inside the comment';
  ID_NC_NESTED = 'CAPTURE: NestedCallRhs renders the WHOLE nested call, never a "ConcatPath(" fragment';
  ID_MEM_WRITTEN = 'MEMBERS: DefaultCfg''s doc block was written at all (so the checks below are not over an absent block)';
  ID_MEM_NOOBS = 'MEMBERS: DefaultCfg emits NO Observed: -- Result.<Field> := is not a return value';
  ID_MEM_TYPE = 'MEMBERS: DefaultCfg emits a TYPE-ONLY <returns> (member assignment still yields no mined claim)';
  ID_HOVER_A = 'HOVER: AnonHost''s hover returns the SAME single expression autodoc rendered';
  ID_HOVER_P = 'HOVER: PrevIdx''s hover returns NOTHING, exactly as its <returns> was suppressed';
  ID_IDEMP = 'IDEMPOTENT: a second --apply after a reindex is byte-identical';
  ID_ASCII = 'every emitted /// line is 7-bit ASCII';
  ID_FGN_ADJ = 'PRECONDITION (foreign): ForeignA precedes ForeignB, and the line above ForeignA''s header is BLANK';
  ID_FGN_UPD = 'PRECONDITION (foreign): the UPDATE moved exactly ONE ForeignB row';
  ID_FGN_READS = 'PRECONDITION (foreign): ForeignB''s span now READS the doctored range -- it begins one line ABOVE ForeignA''s header and COVERS ForeignA''s body';
  ID_FGN_INSIDE = 'PRECONDITION (foreign): ForeignA''s own ''Result := A * 7'' lies INSIDE ForeignB''s doctored span';
  ID_FGN_NOADOPT = 'FOREIGN: ForeignB does NOT adopt ForeignA''s return value "A * 7"';
  ID_FGN_NONE = 'FOREIGN: ForeignB hovers NOTHING AT ALL over a span that heads another routine -- absence over wrong';
  ID_FGN_ONE = 'FOREIGN: exactly ONE ///-prefixed "Observed:" line in the file names "A * 7" -- ForeignA''s own, and no other';
  ID_SN2_ADJ = 'PRECONDITION (same-name): TAlpha.Same precedes TBeta.Same, and the line above TAlpha.Same''s header is BLANK';
  ID_SN2_HOLE = 'PRECONDITION (same-name): the header the anchor lands on declares TAlpha.Same, whose LAST dotted component is TBeta.Same''s simple name';
  ID_SN2_UPD = 'PRECONDITION (same-name): the UPDATE moved exactly ONE row, TBeta.Same''s';
  ID_SN2_READS = 'PRECONDITION (same-name): TBeta.Same''s span now READS the doctored range -- one line ABOVE TAlpha.Same''s header, COVERING TAlpha.Same''s body -- and TAlpha.Same''s own span is UNTOUCHED';
  ID_SN2_INSIDE = 'PRECONDITION (same-name): TAlpha.Same''s own ''Result := A * 11'' lies INSIDE TBeta.Same''s doctored span';
  ID_SN2_NOADOPT = 'SAME-NAME: TBeta.Same does NOT adopt TAlpha.Same''s return value "A * 11" -- a matching SIMPLE name is not a matching routine';
  ID_SN2_OWN = 'SAME-NAME: TBeta.Same hovers its OWN value "A * 22" or NOTHING AT ALL -- never the same-named neighbour''s';
  ID_SN2_ONE = 'SAME-NAME: exactly ONE ///-prefixed "Observed:" line in the file names "A * 11" -- TAlpha.Same''s own, and no other';

type
  // Generic table row: meaning of A..D is given at each table.
  TItem = record
    N, A, B, C, D: string;
  end;

  TSpan = record
    S, E: Integer;
  end;

  TQRow = record
    QName, Section: string;
    StartLine, ImplS, ImplE: Integer;
  end;

function It(const pN: string; const pA: string = ''; const pB: string = ''; const pC: string = ''; const pD: string = ''): TItem;
begin
  Result.N:= pN;
  Result.A:= pA;
  Result.B:= pB;
  Result.C:= pC;
  Result.D:= pD;
end;

{ ---- tables (shared by the scenarios and the id registry) ---- }

// Host table: N = host, A = line regex, B = what.
function HostItems: TArray<TItem>;
begin
  Result:= [It('AnonHost', 'Result := AInner\.Beta', 'the anonymous method''s Result'),
    It('LocalHost', 'Result := X \* 5', 'the local routine Twice''s Result')];
end;

// Mutation precondition table: N = routine, A = line regex, B = what.
function MutPreItems: TArray<TItem>;
begin
  Result:= [It('PrevIdx', 'Dec\(Result\)', 'a Dec(Result) mutation'),
    It('Accum', 'Result := Result \+ ', 'a self-referential Result := Result + x')];
end;

// Parameterless procedural type table: N = routine, A = line regex, B = what.
function ProcVarItems: TArray<TItem>;
begin
  Result:= [It('ParamlessProcVar', 'F: function: Integer;', 'a PARAMETERLESS procedural-type VAR'),
    It('LocalProcTypeDecl', 'TGetter = function: Integer;', 'a PARAMETERLESS procedural-type local TYPE')];
end;

// Not-code table: N = routine, A = line regex, B = what.
function NotCodeItems: TArray<TItem>;
begin
  Result:= [It('BraceCommentInc', '\{ old implementation: Inc\(Result\); \}', 'Inc(Result) inside a {...} comment'),
    It('BraceCommentSelfRef', '\{ was: Result := Result \+ 1; \}', 'a self-referential Result := inside a {...} comment'),
    It('ParenStarSetLength', '\(\* dead: SetLength\(Result, A\); \*\)', 'SetLength(Result, ..) inside a (*..*) comment'),
    It('StrLiteralResult', 'Format\(''Result := Result \+ 1; %d''', '''Result := Result + 1'' inside a STRING LITERAL')];
end;

function Names21: TArray<string>;
begin
  Result:= ['PlainSum', 'DoubleIt', 'ConcatPath', 'PrevIdx', 'Accum', 'DefaultCfg', 'NestedCallRhs', 'MultiLineRhs', 'OneLiner',
    'AnonHost', 'LocalHost', 'InlineProcVar', 'ParamlessProcVar', 'LocalProcTypeDecl', 'BraceCommentInc', 'BraceCommentSelfRef',
    'ParenStarSetLength', 'StrLiteralResult', 'ClassLag', 'ForeignA', 'ForeignB'];
end;

// Same-simple-name pair: N = key, A = qualified name.
function SamePair: TArray<TItem>;
begin
  Result:= [It('TAlpha.Same', 'returns.TAlpha.Same'), It('TBeta.Same', 'returns.TBeta.Same')];
end;

function Control19: TArray<string>;
begin
  Result:= ['PlainSum', 'DoubleIt', 'ConcatPath', 'NestedCallRhs', 'OneLiner', 'AnonHost', 'LocalHost', 'InlineProcVar',
    'ParamlessProcVar', 'LocalProcTypeDecl', 'BraceCommentInc', 'BraceCommentSelfRef', 'ParenStarSetLength', 'StrLiteralResult',
    'ClassLag', 'ForeignA', 'ForeignB', 'TAlpha.Same', 'TBeta.Same'];
end;

// Mutation table: N = routine, A = pre-fix sentence, B = why.
function MutItems: TArray<TItem>;
begin
  Result:= [It('PrevIdx', 'Observed: AFrom.', 'Dec(Result) makes the seed a false claim'),
    It('Accum', 'Observed: 0; Result + AItems[I].', 'a self-referential RHS leaks an intermediate')];
end;

// Span baseline table: N = key, A = wanted text, B = why.
function BaseItems: TArray<TItem>;
begin
  Result:= [It('ClassLag', 'A + 41', 'a class method -- its body''s FIRST token is `class`'),
    It('ForeignA', 'A * 7', 'the routine a doctored ForeignB span lands in'),
    It('ForeignB', 'A - 7', 'the victim of that doctored span'),
    It('TAlpha.Same', 'A * 11', 'the routine a doctored TBeta.Same span lands in -- SAME simple name'),
    It('TBeta.Same', 'A * 22', 'the victim of that doctored span')];
end;

// Leak strings of the NESTED file-wide check.
function Leaks: TArray<string>;
begin
  Result:= ['AInner.Beta', 'X * 5'];
end;

function MemberFields: TArray<string>;
begin
  Result:= ['Alpha', 'Beta', 'Gamma', 'Delta', 'Sigma', 'Omega'];
end;

// Lag table: N = routine, A = qualified name, B = header regex, C = wanted return, D = why.
function LagItems: TArray<TItem>;
begin
  Result:= [It('PlainSum', 'returns.PlainSum', '^function\s+PlainSum\(', 'A + B', 'a plain routine -- RED before the fix'),
    It('AnonHost', 'returns.AnonHost', '^function\s+AnonHost\(', 'F(ACfg) + 1',
      'a host whose ANONYMOUS method opens after its own begin -- RED before the fix'),
    It('LocalHost', 'returns.LocalHost', '^function\s+LocalHost\(', 'Twice(A) + 1',
      'a host with a NAMED nested routine -- green before the fix, kept as its control'),
    It('ClassLag', 'returns.TBox.ClassLag', '^class\s+function\s+TBox\.ClassLag\(', 'A + 41',
      'a CLASS method, whose body''s first token is `class` -- RED at 55bcdaf, "returns":[]')];
end;

// Foreign control table: N = routine, A = wanted return.
function ForeignControls: TArray<TItem>;
begin
  Result:= [It('ForeignA', 'A * 7'), It('ForeignB', 'A - 7')];
end;

// Same-name control table: N = qualified name, A = wanted return.
function SameControls: TArray<TItem>;
begin
  Result:= [It('returns.TAlpha.Same', 'A * 11'), It('returns.TBeta.Same', 'A * 22')];
end;

{ ---- id builders ---- }

function IdSpan(const pN, pWhat: string): string;
begin
  Result:= 'PRECONDITION: ' + pN + '''s indexed impl span CONTAINS ' + pWhat;
end;

function IdProcVar(const pN, pWhat: string): string;
begin
  Result:= 'PRECONDITION: ' + pN + ' declares ' + pWhat + ' inside its indexed span, with NO parentheses to disarm the detector';
end;

function IdResolved(const pN: string): string;
begin
  Result:= pN + INTF;
end;

function IdCtl(const pN: string): string;
begin
  Result:= 'CONTROL: ' + pN + ' still renders an Observed: line';
end;

function IdMut1(const pN, pWhy: string): string;
begin
  Result:= 'MUTATION: ' + pN + ' emits NO Observed: at all (' + pWhy + ')';
end;

function IdMut2(const pN: string): string;
begin
  Result:= 'MUTATION: ' + pN + ' emits a TYPE-ONLY <returns> (declared type, no mined claim)';
end;

function IdMut3(const pN, pWas: string): string;
begin
  Result:= 'MUTATION: the sentence that used to ship for ' + pN + ' -- ''' + pWas + ''' -- is nowhere in the file';
end;

function IdLeak(const pLeak: string): string;
begin
  Result:= 'NESTED: ''' + pLeak + ''' (a nested routine''s own Result) appears in NO doc comment in the file';
end;

function IdBase(const pN, pWhy, pWant: string): string;
begin
  Result:= 'SPAN-BASELINE: ' + pN + ' (' + pWhy + ') renders exactly ""' + pWant + '"" with its TRUE span';
end;

function IdMem(const pField: string): string;
begin
  Result:= 'MEMBERS: no <returns> line in the file enumerates the member ''' + pField + '''';
end;

function IdLagA(const pN: string): string;
begin
  Result:= 'PRECONDITION (lag): ' + pN + '''s TRUE span starts on its header line, and the line above it is BLANK';
end;

function IdLagB(const pN, pWant: string): string;
begin
  Result:= 'CONTROL (lag): with its TRUE span, ' + pN + ' hovers exactly ''' + pWant + '''';
end;

function IdLagC(const pN: string): string;
begin
  Result:= 'PRECONDITION (lag): the UPDATE moved exactly ONE ' + pN + ' row back by a line';
end;

function IdLagD(const pN: string): string;
begin
  Result:= 'PRECONDITION (lag): ' + pN + '''s span now READS one line before the header, ending where it did';
end;

function IdLagE(const pN, pLead: string): string;
begin
  Result:= 'PRECONDITION (lag): the FIRST token of ' + pN + '''s lagged body is ''' + pLead + '''';
end;

function IdLagF(const pN, pWhy, pWant: string): string;
begin
  Result:= 'LAG: ' + pN + ' (' + pWhy + ') still hovers exactly ''' + pWant + ''' with a span that starts one line early';
end;

function IdLagMask(const pN, pLeak: string): string;
begin
  Result:= 'LAG: ' + pN + '''s lagged span still masks its nested routine -- ''' + pLeak + ''' is not among its returns';
end;

function IdFgnCtl(const pN, pWant: string): string;
begin
  Result:= 'CONTROL (foreign): with its TRUE span, ' + pN + ' hovers exactly ''' + pWant + '''';
end;

function IdSnCtl(const pQ, pWant: string): string;
begin
  Result:= 'CONTROL (same-name): with its TRUE span, ' + pQ + ' hovers exactly ''' + pWant + '''';
end;

function WantLead(const pN: string): string;
begin
  Result:= (if SameText(pN, 'ClassLag') then 'class' else 'function');
end;

{ ---- generic helpers ---- }

function Has(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

function LineAt(const pLines: TArray<string>; pIx: Integer): string;
begin
  Result:= (if (pIx >= 0) and (pIx <= High(pLines)) then pLines[pIx] else '');  // dl:ok manual-inrange@f2da -- REVIEWED 2026-12-07 DTEST5A: mirrors the runner -ge / -le span test literally
end;

function ReadLinesNoPara(const pPath: string): TArray<string>;
begin
  Result:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Result) do
    Result[I]:= TRegEx.Replace(Result[I], '</?para>', '', [roIgnoreCase]);
end;

function ReadTextNoPara(const pPath: string): string;
begin
  Result:= TRegEx.Replace(TFile.ReadAllText(pPath), '</?para>', '', [roIgnoreCase]);
end;

function Md5(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

function JoinInts(const pInts: TArray<Integer>): string;
begin
  Result:= '';
  for var V: Integer in pInts do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(V);
end;

function SpanText(const pSpan: TSpan): string;
begin
  Result:= IntToStr(pSpan.S) + '..' + IntToStr(pSpan.E);
end;

/// 1-based line numbers of pLines matching pRx (the runner's Find-Lines).
function FindLines(const pLines: TArray<string>; const pRx: string): TArray<Integer>;
begin
  Result:= [];
  for var I: Integer:= 0 to High(pLines) do
    if Has(pLines[I], pRx) then
      Result:= Result + [I + 1];
end;

function InSpan(const pLines: TArray<Integer>; const pSpan: TSpan): TArray<Integer>;
begin
  Result:= [];
  for var V: Integer in pLines do
    if (V >= pSpan.S) and (V <= pSpan.E) then  // dl:ok manual-inrange@5925 -- REVIEWED 2026-12-07 DTEST5A: mirrors the runner -ge / -le span test literally
      Result:= Result + [V];
end;

function ContainsText(const pItems: TArray<string>; const pWhat: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if SameText(S, pWhat) then
      Exit(True);
end;

function Flat(const pBlock: string): string;
begin
  Result:= pBlock.Replace(#10, ' | ');
end;

function JsonInt(pObj: TJSONValue; const pKey: string): Integer;
begin
  Result:= 0;
  if pObj is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
  if (V = nil) or (V is TJSONNull) then
    Exit;
  Result:= (if V is TJSONNumber then TJSONNumber(V).AsInt else StrToIntDef(V.Value, 0));
end;

function JsonStr(pObj: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pObj is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
  if (V = nil) or (V is TJSONNull) then
    Exit;
  Result:= (if V is TJSONString then TJSONString(V).Value else V.ToJSON);
end;

/// `query --name pName --db pDb --json` as rows; empty when stdout is not JSON.
function QueryRows(const pDb, pName, pCwd: string): TArray<TQRow>;
begin
  Result:= [];
  var V: TJSONValue:= TJSONObject.ParseJSONValue(T5S5.Eng(['query', '--name', pName, '--db', pDb, '--json'], pCwd).StdOut.Trim);
  if V = nil then
    Exit;
  try
    var Items: TArray<TJSONValue>:= [];
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        Items:= Items + [E]
    else
      Items:= [V];
    for var E: TJSONValue in Items do
    begin
      var R: TQRow;
      R.QName:= JsonStr(E, 'qualified_name');
      R.Section:= JsonStr(E, 'section');
      R.StartLine:= JsonInt(E, 'start_line');
      R.ImplS:= JsonInt(E, 'impl_start_line');
      R.ImplE:= JsonInt(E, 'impl_end_line');
      Result:= Result + [R];
    end;
  finally
    V.Free;
  end;
end;

function SimpleName(const pQName: string): string;
begin
  Result:= pQName.Substring(pQName.LastIndexOf('.') + 1);
end;

function DeclLine(const pDb, pName, pCwd: string): Integer;
begin
  Result:= 0;
  for var R: TQRow in QueryRows(pDb, pName, pCwd) do
    if SameText(R.Section, 'interface') then
      Exit(R.StartLine);
end;

function ImplSpan(const pDb, pName, pCwd: string): TSpan;
begin
  Result.S:= 0;
  Result.E:= 0;
  for var R: TQRow in QueryRows(pDb, pName, pCwd) do
    if R.ImplS > 0 then
    begin
      Result.S:= R.ImplS;
      Result.E:= R.ImplE;
      Exit;
    end;
end;

function DeclLineQ(const pDb, pQName, pCwd: string): Integer;
begin
  Result:= 0;
  for var R: TQRow in QueryRows(pDb, SimpleName(pQName), pCwd) do
    if SameText(R.QName, pQName) and SameText(R.Section, 'interface') then
      Exit(R.StartLine);
end;

function ImplSpanQ(const pDb, pQName, pCwd: string): TSpan;
begin
  Result.S:= 0;
  Result.E:= 0;
  for var R: TQRow in QueryRows(pDb, SimpleName(pQName), pCwd) do
    if SameText(R.QName, pQName) and (R.ImplS > 0) then
    begin
      Result.S:= R.ImplS;
      Result.E:= R.ImplE;
      Exit;
    end;
end;

function DocBlockAtLine(const pLines: TArray<string>; pDecl: Integer): string;
begin
  Result:= '';
  var I: Integer:= pDecl - 2;
  if (I < 0) or (I > High(pLines)) then
    Exit;
  if pLines[I].Trim = '' then
    Dec(I);
  while (I >= 0) and Has(pLines[I], '^\s*///') do
  begin
    Result:= pLines[I].Trim + (if Result = '' then '' else #10 + Result);
    Dec(I);
  end;
end;

/// The 'Observed: ...' payload of the <returns> tag of a doc block, or ''.
function Observed(const pBlock: string): string;
begin
  var M: TMatch:= TRegEx.Match(pBlock, '(?s)<returns>(?:<!--[^>]*-->)?[^<]*?Observed:\s*(.*?)\.?</returns>', [roIgnoreCase]);
  if M.Success then
  begin
    var V: string:= TRegEx.Replace(M.Groups[1].Value, '\s*///\s?', ' ', [roIgnoreCase]);
    Result:= TRegEx.Replace(V, '\s{2,}', ' ', [roIgnoreCase]).Trim;
  end
  else
    Result:= '';
end;

/// The payload of the managed block's 'Calls:' line, or ''.
function Calls(const pBlock: string): string;
begin
  var M: TMatch:= TRegEx.Match(pBlock, '(?m)^\s*///\s*Calls:\s*(.*?)\s*$', [roIgnoreCase]);
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

function JsonText(pValue: TJSONValue): string;
begin
  if (pValue = nil) or (pValue is TJSONNull) then
    Exit('');
  Result:= (if pValue is TJSONString then TJSONString(pValue).Value else pValue.ToJSON);
end;

function HoverRaw(const pDb, pQName, pCwd: string): string;
begin
  Result:= T5S5.Eng(['hover', '--qname', pQName, '--db', pDb, '--format', 'json'], pCwd).StdOut.Replace(#13, '').Replace(#10, '');
end;

/// Parses a hover JSON text; pRet is the `returns` list (a missing / null `returns` is ONE empty element, like @($null)).
function ParseHover(const pRaw: string; out pRet: TArray<string>): Boolean;
begin
  pRet:= [];
  Result:= False;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(TRegEx.Replace(pRaw, '\s*FTS5 probe:.*$', '', [roIgnoreCase]));
  if V = nil then
    Exit;
  try
    var O: TJSONValue:= V;
    if V is TJSONArray then
    begin
      if TJSONArray(V).Count = 0 then
        Exit;
      O:= TJSONArray(V).Items[0];
    end;
    if O is not TJSONObject then
      Exit;
    Result:= True;
    var R: TJSONValue:= TJSONObject(O).GetValue('returns');
    if (R = nil) or (R is TJSONNull) then
      pRet:= ['']
    else if R is TJSONArray then
      for var E: TJSONValue in TJSONArray(R) do
        pRet:= pRet + [JsonText(E)]
    else
      pRet:= [JsonText(R)];
  finally
    V.Free;
  end;
end;

function HoverReturns(const pDb, pQName, pCwd: string): TArray<string>;
begin
  ParseHover(HoverRaw(pDb, pQName, pCwd), Result);
end;

/// Runs one statement on the scratch index DB through FireDAC (the runner's DlSqlite ExecChanges); the changed-row count as text.
function ExecChanges(const pDb, pSql: string): string;
begin
  try
    var C: TFDConnection:= TFDConnection.Create(nil);
    try
      C.DriverName:= 'SQLite';
      C.Params.Values['Database']:= pDb;
      C.LoginPrompt:= False;
      C.Open;
      Result:= IntToStr(C.ExecSQL(pSql));
    finally
      C.Free;
    end;
  except { a failed UPDATE is the check's red verdict, the text carries the error }
    on E: Exception do
      Result:= 'error: ' + E.Message;
  end;
end;

// Stages the fixture in <pWork>\<pSub> and indexes it.
procedure Stage(const pWork, pSub, pCwd: string; out pSc, pTgt, pDb: string);
begin
  pSc:= TPath.Combine(pWork, pSub);
  TDirectory.CreateDirectory(pSc);
  pTgt:= TPath.Combine(pSc, 'returns.pas');
  pDb:= TPath.Combine(pSc, 'r.sqlite');
  TFile.Copy(TDLPaths.Repo(FIXTURE), pTgt, True);
  T5S5.Eng(['index', pSc, '--db', pDb], pCwd);
end;

{ ---- scenario 1: apply ---- }

procedure CheckMutation(pRec: TC4Rec; const pLines: TArray<string>; pBlocks: TDictionary<string, string>);
begin
  for var P: TItem in MutItems do
  begin
    var Blk: string:= pBlocks[P.N];  // dl:ok dictionary-get-without-check@6dd7 -- REVIEWED 2026-12-07 DTEST5A: the key set is fixed by the same loop that filled the dictionary just above
    pRec.Add(IdMut1(P.N, P.B), Observed(Blk) = '', Flat(Blk));
    pRec.Add(IdMut2(P.N), Has(Blk, TYPE_ONLY), Flat(Blk));
    var Bad: TArray<string>:= [];
    for var L: string in pLines do
      if Has(L, '^\s*///') and Has(L, TRegEx.Escape(P.A)) then
        Bad:= Bad + [L];
    pRec.Add(IdMut3(P.N, P.A), Length(Bad) = 0, string.Join(' | ', Bad));
  end;
end;

procedure ScenarioMain(pRec: TC4Rec; const pWork, pCwd: string);  // dl:ok cyclomatic-complexity@1840 -- REVIEWED 2026-12-07 DTEST5A: one script transcribed check for check from the runner; each id maps to one FRec.Add in run order
begin
  var Sc, Tgt, Db: string;
  Stage(pWork, 'main', pCwd, Sc, Tgt, Db);
  var Pre: TArray<string>:= ReadLinesNoPara(Tgt);

  // PRECONDITIONS: derived from the index + the pre-apply source.
  for var P: TItem in HostItems do
  begin
    var Span: TSpan:= ImplSpan(Db, P.N, pCwd);
    var Ln: TArray<Integer>:= FindLines(Pre, P.A);
    pRec.Add(IdSpan(P.N, P.B), (Span.S > 0) and (Length(Ln) = 1) and (Ln[0] >= Span.S) and (Ln[0] <= Span.E),
      'span=' + SpanText(Span) + ' line=' + JoinInts(Ln));
  end;
  var TwiceSpan: TSpan:= ImplSpan(Db, 'Twice', pCwd);
  var HostSpan: TSpan:= ImplSpan(Db, 'LocalHost', pCwd);
  pRec.Add(ID_TWICE_IDX, TwiceSpan.S > 0, 'span=' + SpanText(TwiceSpan));
  pRec.Add(ID_TWICE_IN, (TwiceSpan.S > 0) and (HostSpan.S > 0) and (TwiceSpan.S >= HostSpan.S) and (TwiceSpan.E <= HostSpan.E),
    'twice=' + SpanText(TwiceSpan) + ' host=' + SpanText(HostSpan));

  for var P: TItem in MutPreItems do
  begin
    var Span: TSpan:= ImplSpan(Db, P.N, pCwd);
    var Ln: TArray<Integer>:= FindLines(Pre, P.A);
    pRec.Add(IdSpan(P.N, P.B), (Span.S > 0) and (Length(InSpan(Ln, Span)) = 1), 'lines=' + JoinInts(Ln));
  end;

  var MlSpan: TSpan:= ImplSpan(Db, 'MultiLineRhs', pCwd);
  var MlLn: TArray<Integer>:= FindLines(Pre, 'Result := \(A > 0\) and');
  var MlOk: Boolean:= (MlSpan.S > 0) and (Length(MlLn) = 1) and (MlLn[0] >= MlSpan.S) and (MlLn[0] <= MlSpan.E)  // dl:ok boolean-expression-complexity@cc80 -- REVIEWED 2026-12-07 DTEST5A: the runner precondition expression, kept literal so it can be compared with the runner
    and not Has(LineAt(Pre, MlLn[0] - 1), ';') and Has(LineAt(Pre, MlLn[0]), ';');
  pRec.Add(ID_ML_PRE, MlOk, 'span=' + SpanText(MlSpan) + ' line=' + JoinInts(MlLn));

  var OlSpan: TSpan:= ImplSpan(Db, 'OneLiner', pCwd);
  var OlLn: TArray<Integer>:= FindLines(Pre, 'Result := A \* 3');
  var OlTxt: string:= (if Length(OlLn) = 1 then LineAt(Pre, OlLn[0] - 1) else '');
  var OlM: TMatch:= TRegEx.Match(OlTxt, 'Result := A \* 3(.*)$', [roIgnoreCase]);
  var OlTail: string:= (if OlM.Success then OlM.Groups[1].Value else '');
  pRec.Add(ID_OL_PRE, (OlSpan.S > 0) and (Length(OlLn) = 1) and (OlLn[0] >= OlSpan.S) and (OlLn[0] <= OlSpan.E) and Has(OlTail, '^\s+end'),
    'tail=' + OlTail);

  var NcSpan: TSpan:= ImplSpan(Db, 'NestedCallRhs', pCwd);
  var NcLn: TArray<Integer>:= FindLines(Pre, 'Result := ConcatPath\( ConcatPath\(');
  var NcTxt: string:= (if Length(NcLn) = 1 then LineAt(Pre, NcLn[0] - 1) else '');
  pRec.Add(ID_NC_PRE, (NcSpan.S > 0) and (Length(NcLn) = 1) and (NcLn[0] >= NcSpan.S) and (NcLn[0] <= NcSpan.E) and Has(NcTxt.TrimRight, ';$'),
    'line=' + JoinInts(NcLn) + ' :: ' + NcTxt.Trim);

  var DcSpan: TSpan:= ImplSpan(Db, 'DefaultCfg', pCwd);
  var DcHits: TArray<string>:= [];
  for var F: string in MemberFields do
    if Length(InSpan(FindLines(Pre, 'Result\.' + F + '\s*:='), DcSpan)) > 0 then
      DcHits:= DcHits + [F];
  pRec.Add(ID_DC_PRE, (DcSpan.S > 0) and (Length(DcHits) = DEFAULT_FIELDS), 'fields=' + string.Join(',', DcHits));

  var IpSpan: TSpan:= ImplSpan(Db, 'InlineProcVar', pCwd);
  var IpLn: TArray<Integer>:= FindLines(Pre, 'F: function\(X: Integer\): Integer;');
  pRec.Add(ID_IP_PRE, (IpSpan.S > 0) and (Length(IpLn) = 1) and (IpLn[0] >= IpSpan.S) and (IpLn[0] <= IpSpan.E),
    'span=' + SpanText(IpSpan) + ' line=' + JoinInts(IpLn));

  for var P: TItem in ProcVarItems do
  begin
    var Span: TSpan:= ImplSpan(Db, P.N, pCwd);
    var Ln: TArray<Integer>:= FindLines(Pre, P.A);
    var Inn: TArray<Integer>:= InSpan(Ln, Span);
    var NoParen: Boolean:= (Length(Inn) = 1) and not Has(LineAt(Pre, Inn[0] - 1), '\(');
    pRec.Add(IdProcVar(P.N, P.B), (Span.S > 0) and (Length(Inn) = 1) and NoParen,
      'span=' + SpanText(Span) + ' lines=' + JoinInts(Ln));
  end;

  var SnRows: TArray<TQRow>:= QueryRows(Db, 'Same', pCwd);
  var SnQ: TArray<string>:= [];
  for var R: TQRow in SnRows do
    if not ContainsText(SnQ, R.QName) then
      SnQ:= SnQ + [R.QName];
  TArray.Sort<string>(SnQ, TIStringComparer.Ordinal);
  pRec.Add(ID_SN_TWO, (Length(SnQ) = 2) and ContainsText(SnQ, 'returns.TAlpha.Same') and ContainsText(SnQ, 'returns.TBeta.Same'),
    'qnames=' + string.Join(',', SnQ));
  var SnA: TSpan:= ImplSpanQ(Db, 'returns.TAlpha.Same', pCwd);
  var SnB: TSpan:= ImplSpanQ(Db, 'returns.TBeta.Same', pCwd);
  pRec.Add(ID_SN_ADJ, (SnA.S > 1) and (SnB.S > SnA.E) and (LineAt(Pre, SnA.S - 2).Trim = '')
    and Has(LineAt(Pre, SnA.S - 1), '^class\s+function\s+TAlpha\.Same\('),
    'TAlpha.Same ' + SpanText(SnA) + ' TBeta.Same ' + SpanText(SnB) + ' above=[' + LineAt(Pre, SnA.S - 2) + '] header=[' + LineAt(Pre, SnA.S - 1) + ']');

  for var P: TItem in NotCodeItems do
  begin
    var Span: TSpan:= ImplSpan(Db, P.N, pCwd);
    var Ln: TArray<Integer>:= FindLines(Pre, P.A);
    pRec.Add(IdSpan(P.N, P.B), (Span.S > 0) and (Length(InSpan(Ln, Span)) = 1), 'span=' + SpanText(Span) + ' lines=' + JoinInts(Ln));
  end;

  // APPLY
  T5S5.Eng(['document', '--unit', Tgt, '--db', Db, '--apply'], pCwd);
  var Md5a: string:= Md5(Tgt);
  T5S5.Eng(['index', Sc, '--db', Db], pCwd);
  var Text: string:= ReadTextNoPara(Tgt);
  var Lines: TArray<string>:= ReadLinesNoPara(Tgt);

  var Blocks: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  try
    for var Nm: string in Names21 do
    begin
      var Ln: Integer:= DeclLine(Db, Nm, pCwd);
      pRec.Add(IdResolved(Nm), Ln > 0, 'line=' + IntToStr(Ln));
      Blocks.AddOrSetValue(Nm, DocBlockAtLine(Lines, Ln));
    end;
    for var P: TItem in SamePair do
    begin
      var Ln: Integer:= DeclLineQ(Db, P.A, pCwd);
      pRec.Add(IdResolved(P.A), Ln > 0, 'line=' + IntToStr(Ln));
      Blocks.AddOrSetValue(P.N, DocBlockAtLine(Lines, Ln));
    end;

    var ObsLines: Integer:= 0;
    for var L: string in Lines do
      if Has(L, '^\s*///') and Has(L, 'Observed:') then
        Inc(ObsLines);
    pRec.Add(ID_CTRL19, ObsLines = CONTROL_OBSERVED, 'count=' + IntToStr(ObsLines));
    for var Nm: string in Control19 do
      pRec.Add(IdCtl(Nm), Observed(Blocks[Nm]) <> '', Flat(Blocks[Nm]));

    CheckMutation(pRec, Lines, Blocks);

    pRec.Add(ID_ML_NONE, Observed(Blocks['MultiLineRhs']) = '', Flat(Blocks['MultiLineRhs']));
    pRec.Add(ID_ML_TYPE, Has(Blocks['MultiLineRhs'], TYPE_ONLY), Flat(Blocks['MultiLineRhs']));
    pRec.Add(ID_UNBAL, not Has(Text, '\(A &gt; 0\) and'), '');

    pRec.Add(ID_OL_EXACT, SameText(Observed(Blocks['OneLiner']), 'A * 3'), Flat(Blocks['OneLiner']));
    var OlRet: TArray<string>:= [];
    for var S: string in Blocks['OneLiner'].Split([#10]) do
      if Has(S, '<returns>') then
        OlRet:= OlRet + [S];
    pRec.Add(ID_OL_LEAK, (Length(OlRet) = 1) and not Has(OlRet[0], '(?:\bend\b|\belse\b|Result :=)'), string.Join(' | ', OlRet));

    pRec.Add(ID_NEST_ANON, SameText(Observed(Blocks['AnonHost']), 'F(ACfg) + 1'), Flat(Blocks['AnonHost']));
    pRec.Add(ID_NEST_LOCAL, SameText(Observed(Blocks['LocalHost']), 'Twice(A) + 1'), Flat(Blocks['LocalHost']));
    for var Leak: string in Leaks do
    begin
      var Bad: TArray<string>:= [];
      for var L: string in Lines do
        if Has(L, '^\s*///') and Has(L, TRegEx.Escape(Leak)) then
          Bad:= Bad + [L];
      pRec.Add(IdLeak(Leak), Length(Bad) = 0, string.Join(' | ', Bad));
    end;

    pRec.Add(ID_GUARD_IP, SameText(Observed(Blocks['InlineProcVar']), 'F(A) + 9'), Flat(Blocks['InlineProcVar']));
    pRec.Add(ID_GUARD_PL, SameText(Observed(Blocks['ParamlessProcVar']), 'F() + A'), Flat(Blocks['ParamlessProcVar']));
    pRec.Add(ID_GUARD_LT, SameText(Observed(Blocks['LocalProcTypeDecl']), 'G() + A'), Flat(Blocks['LocalProcTypeDecl']));

    pRec.Add(ID_CALLS_ANON, SameText(Calls(Blocks['AnonHost']), 'F'), Flat(Blocks['AnonHost']));
    pRec.Add(ID_CALLS_IP, SameText(Calls(Blocks['InlineProcVar']), 'F'), Flat(Blocks['InlineProcVar']));
    var CallsLines: TArray<string>:= [];
    for var L: string in Lines do
      if Has(L, '^\s*///\s*Calls:') then
        CallsLines:= CallsLines + [L];
    pRec.Add(ID_CALLS_ANY, Length(CallsLines) >= MIN_CALLS_LINES, 'count=' + IntToStr(Length(CallsLines)));
    var KwCallees: TArray<string>:= [];
    for var Cl: string in CallsLines do
      for var Callee: string in TRegEx.Replace(Cl, '^\s*///\s*Calls:\s*', '', [roIgnoreCase]).Split([',']) do
        if Has(Callee.Trim, '^(function|procedure|constructor|destructor)$') then
          KwCallees:= KwCallees + [Cl];
    pRec.Add(ID_CALLS_KW, Length(KwCallees) = 0, string.Join(' | ', KwCallees));

    for var P: TItem in BaseItems do
      pRec.Add(IdBase(P.N, P.B, P.A), SameText(Observed(Blocks[P.N]), P.A), Flat(Blocks[P.N]));

    pRec.Add(ID_NC_INC, SameText(Observed(Blocks['BraceCommentInc']), 'A + 100'), Flat(Blocks['BraceCommentInc']));
    pRec.Add(ID_NC_PAREN, SameText(Observed(Blocks['ParenStarSetLength']), '''p'' + IntToStr(A)'), Flat(Blocks['ParenStarSetLength']));
    pRec.Add(ID_NC_STR, SameText(Observed(Blocks['StrLiteralResult']), 'Format(''Result := Result + 1; %d'', [A])'),
      Flat(Blocks['StrLiteralResult']));
    pRec.Add(ID_NC_SELF, SameText(Observed(Blocks['BraceCommentSelfRef']), 'A + 200'), Flat(Blocks['BraceCommentSelfRef']));
    pRec.Add(ID_NC_SELF_BLK, Has(Blocks['BraceCommentSelfRef'], 'Observed:') and not Has(Blocks['BraceCommentSelfRef'], 'Result \+ 1'),
      Flat(Blocks['BraceCommentSelfRef']));

    pRec.Add(ID_NC_NESTED, SameText(Observed(Blocks['NestedCallRhs']), 'ConcatPath( ConcatPath(ADir, ''sub''), AName)'),
      Flat(Blocks['NestedCallRhs']));

    pRec.Add(ID_MEM_WRITTEN, Has(Blocks['DefaultCfg'], '///'), Flat(Blocks['DefaultCfg']));
    pRec.Add(ID_MEM_NOOBS, Observed(Blocks['DefaultCfg']) = '', Flat(Blocks['DefaultCfg']));
    pRec.Add(ID_MEM_TYPE, Has(Blocks['DefaultCfg'], TYPE_ONLY), Flat(Blocks['DefaultCfg']));
    var RetLines: TArray<string>:= [];
    for var L: string in Lines do
      if Has(L, '^\s*///') and Has(L, '<returns>') then
        RetLines:= RetLines + [L];
    for var F: string in MemberFields do
    begin
      var Bad: TArray<string>:= [];
      for var L: string in RetLines do
        if Has(L, '\.' + F + '\b') then
          Bad:= Bad + [L];
      pRec.Add(IdMem(F), Length(Bad) = 0, string.Join(' | ', Bad));
    end;
  finally
    Blocks.Free;
  end;

  // HOVER and autodoc share the miner.
  var HvA: string:= HoverRaw(Db, 'returns.AnonHost', pCwd);
  var HvP: string:= HoverRaw(Db, 'returns.PrevIdx', pCwd);
  var RA, RP: TArray<string>;
  var OkA: Boolean:= ParseHover(HvA, RA);
  var OkP: Boolean:= ParseHover(HvP, RP);
  pRec.Add(ID_HOVER_A, OkA and (Length(RA) = 1) and SameText(RA[0], 'F(ACfg) + 1'), HvA);
  pRec.Add(ID_HOVER_P, OkP and (Length(RP) = 0), HvP);

  // Idempotency + ASCII.
  T5S5.Eng(['document', '--unit', Tgt, '--db', Db, '--apply', '--json'], pCwd);
  var Md5b: string:= Md5(Tgt);
  pRec.Add(ID_IDEMP, SameText(Md5a, Md5b), 'c1=' + Md5a + ' c2=' + Md5b);
  var BadAscii: string:= '';
  for var L: string in Lines do
    if Has(L, '^\s*///') then
      for var Ch: Char in L do
        if Ord(Ch) > ASCII_MAX then
        begin
          BadAscii:= BadAscii + (if BadAscii = '' then '' else ' | ') + L;
          Break;
        end;
  pRec.Add(ID_ASCII, BadAscii = '', BadAscii);
end;

{ ---- scenario 2: span one line early ---- }

procedure ScenarioLag(pRec: TC4Rec; const pWork, pCwd: string);
begin
  var Sc, Tgt, Db: string;
  Stage(pWork, 'lag', pCwd, Sc, Tgt, Db);
  var Src: TArray<string>:= ReadLinesNoPara(Tgt);
  for var P: TItem in LagItems do
  begin
    var Span0: TSpan:= ImplSpan(Db, P.N, pCwd);
    pRec.Add(IdLagA(P.N), (Span0.S >= 2) and (LineAt(Src, Span0.S - 2).Trim = '') and Has(LineAt(Src, Span0.S - 1), P.B),
      'above=[' + LineAt(Src, Span0.S - 2) + '] header=[' + LineAt(Src, Span0.S - 1) + ']');
    var Before: TArray<string>:= HoverReturns(Db, P.A, pCwd);
    pRec.Add(IdLagB(P.N, P.C), (Length(Before) = 1) and SameText(Before[0], P.C), 'returns=' + string.Join(',', Before));
    var Rc: string:= ExecChanges(Db, 'UPDATE symbols SET impl_start_line = impl_start_line - 1 WHERE name = ''' + P.N + ''' AND impl_start_line > 0');
    pRec.Add(IdLagC(P.N), Rc.Trim = '1', 'rowcount=' + Rc);
    var Span1: TSpan:= ImplSpan(Db, P.N, pCwd);
    pRec.Add(IdLagD(P.N), (Span1.S = Span0.S - 1) and (Span1.E = Span0.E), 'was=' + SpanText(Span0) + ' now=' + SpanText(Span1));
    var Lead: string:= '';
    for var I: Integer:= Span1.S - 1 to Span1.E - 1 do
      if (I >= 0) and (I <= High(Src)) and (Src[I].Trim <> '') then  // dl:ok manual-inrange@c40f -- REVIEWED 2026-12-07 DTEST5A: mirrors the runner -ge / -le span test literally
      begin
        var M: TMatch:= TRegEx.Match(Src[I], '([A-Za-z_][A-Za-z0-9_]*)', [roIgnoreCase]);
        if M.Success then
          Lead:= M.Groups[1].Value;
        Break;
      end;
    pRec.Add(IdLagE(P.N, WantLead(P.N)), SameText(Lead, WantLead(P.N)), 'lead=' + Lead);
    var After: TArray<string>:= HoverReturns(Db, P.A, pCwd);
    pRec.Add(IdLagF(P.N, P.D, P.C), (Length(After) = 1) and SameText(After[0], P.C), 'returns=' + string.Join(',', After));
  end;
  var Masks: TArray<TItem>:= [It('AnonHost', 'AInner.Beta'), It('LocalHost', 'X * 5')];
  for var P: TItem in Masks do
  begin
    var LagRet: TArray<string>:= HoverReturns(Db, 'returns.' + P.N, pCwd);
    pRec.Add(IdLagMask(P.N, P.A), (Length(LagRet) > 0) and not ContainsText(LagRet, P.A), 'returns=' + string.Join(',', LagRet));
  end;
end;

{ ---- scenario 3: span inside another routine ---- }

procedure ScenarioForeign(pRec: TC4Rec; const pWork, pCwd: string);
begin
  var Sc, Tgt, Db: string;
  Stage(pWork, 'foreign', pCwd, Sc, Tgt, Db);
  var Src: TArray<string>:= ReadLinesNoPara(Tgt);  // dl:ok duplicate-code@3f43 -- REVIEWED 2026-12-07 DTEST5A: the runner repeats the same check block per scenario; the twin mirrors it 1:1 so each id maps to one runner Check
  var SpanA: TSpan:= ImplSpan(Db, 'ForeignA', pCwd);
  var SpanB: TSpan:= ImplSpan(Db, 'ForeignB', pCwd);
  pRec.Add(ID_FGN_ADJ, (SpanA.S > 1) and (SpanB.S > SpanA.E) and (LineAt(Src, SpanA.S - 2).Trim = '')
    and Has(LineAt(Src, SpanA.S - 1), '^function\s+ForeignA\('),
    'A=' + SpanText(SpanA) + ' B=' + SpanText(SpanB) + ' above=[' + LineAt(Src, SpanA.S - 2) + '] header=[' + LineAt(Src, SpanA.S - 1) + ']');
  for var P: TItem in ForeignControls do
  begin
    var R: TArray<string>:= HoverReturns(Db, 'returns.' + P.N, pCwd);
    pRec.Add(IdFgnCtl(P.N, P.A), (Length(R) = 1) and SameText(R[0], P.A), 'returns=' + string.Join(',', R));
  end;
  var Rc3: string:= ExecChanges(Db, 'UPDATE symbols SET impl_start_line = ' + IntToStr(SpanA.S - 1) + ' WHERE name = ''ForeignB'' AND impl_start_line > 0');
  pRec.Add(ID_FGN_UPD, Rc3.Trim = '1', 'rowcount=' + Rc3);
  var SpanB2: TSpan:= ImplSpan(Db, 'ForeignB', pCwd);
  pRec.Add(ID_FGN_READS, (SpanB2.S = SpanA.S - 1) and (SpanB2.E = SpanB.E) and (SpanB2.E >= SpanA.E),
    'was=' + SpanText(SpanB) + ' now=' + SpanText(SpanB2));
  var FgnLn: TArray<Integer>:= FindLines(Src, 'Result := A \* 7');
  pRec.Add(ID_FGN_INSIDE, (Length(FgnLn) = 1) and (FgnLn[0] >= SpanB2.S) and (FgnLn[0] <= SpanB2.E), 'lines=' + JoinInts(FgnLn));
  var FgnRet: TArray<string>:= HoverReturns(Db, 'returns.ForeignB', pCwd);
  pRec.Add(ID_FGN_NOADOPT, not ContainsText(FgnRet, 'A * 7'), 'returns=' + string.Join(',', FgnRet));
  pRec.Add(ID_FGN_NONE, Length(FgnRet) = 0, 'returns=' + string.Join(',', FgnRet));
  T5S5.Eng(['document', '--unit', Tgt, '--db', Db, '--apply'], pCwd);
  var Lines3: TArray<string> := ReadLinesNoPara(Tgt);
  var Bad3: TArray<string>:= [];
  for var L: string in Lines3 do
    if Has(L, '^\s*///') and Has(L, 'Observed:') and Has(L, 'A \* 7') then
      Bad3:= Bad3 + [L];
  pRec.Add(ID_FGN_ONE, Length(Bad3) = 1, string.Join(' | ', Bad3));
end;

{ ---- scenario 4: span inside a same-named sibling ---- }

procedure ScenarioSameName(pRec: TC4Rec; const pWork, pCwd: string);  // dl:ok duplicate-code@bee8 -- REVIEWED 2026-12-07 DTEST5A: the runner repeats the same check block per scenario; the twin mirrors it 1:1 so each id maps to one runner Check
begin
  var Sc, Tgt, Db: string;
  Stage(pWork, 'samename', pCwd, Sc, Tgt, Db);
  var Src: TArray<string>:= ReadLinesNoPara(Tgt);
  var SpanSA: TSpan:= ImplSpanQ(Db, 'returns.TAlpha.Same', pCwd);
  var SpanSB: TSpan:= ImplSpanQ(Db, 'returns.TBeta.Same', pCwd);
  pRec.Add(ID_SN2_ADJ, (SpanSA.S > 1) and (SpanSB.S > SpanSA.E) and (LineAt(Src, SpanSA.S - 2).Trim = '')
    and Has(LineAt(Src, SpanSA.S - 1), '^class\s+function\s+TAlpha\.Same\('),
    'TAlpha.Same ' + SpanText(SpanSA) + ' TBeta.Same ' + SpanText(SpanSB) + ' above=[' + LineAt(Src, SpanSA.S - 2) + '] header=[' + LineAt(Src, SpanSA.S - 1) + ']');
  var SnHdr: string:= LineAt(Src, SpanSA.S - 1);
  var SnLast: string:= '';
  var HM: TMatch:= TRegEx.Match(SnHdr, 'function\s+([A-Za-z_][A-Za-z0-9_.]*)', [roIgnoreCase]);
  if HM.Success then
    SnLast:= SimpleName(HM.Groups[1].Value);
  pRec.Add(ID_SN2_HOLE, SameText(SnLast, 'Same') and Has(SnHdr, 'TAlpha\.Same') and not Has(SnHdr, 'TBeta'),
    'header=[' + SnHdr.Trim + '] last=' + SnLast);
  for var P: TItem in SameControls do
  begin
    var R: TArray<string>:= HoverReturns(Db, P.N, pCwd);  // dl:ok duplicate-code@055d -- REVIEWED 2026-12-07 DTEST5A: the runner repeats the same check block per scenario; the twin mirrors it 1:1 so each id maps to one runner Check
    pRec.Add(IdSnCtl(P.N, P.A), (Length(R) = 1) and SameText(R[0], P.A), 'returns=' + string.Join(',', R));
  end;
  var Rc4: string:= ExecChanges(Db, 'UPDATE symbols SET impl_start_line = ' + IntToStr(SpanSA.S - 1)
    + ' WHERE qualified_name = ''returns.TBeta.Same'' AND impl_start_line > 0');
  pRec.Add(ID_SN2_UPD, Rc4.Trim = '1', 'rowcount=' + Rc4);
  var SpanSB2: TSpan:= ImplSpanQ(Db, 'returns.TBeta.Same', pCwd);
  var SpanSA2: TSpan:= ImplSpanQ(Db, 'returns.TAlpha.Same', pCwd);
  pRec.Add(ID_SN2_READS, (SpanSB2.S = SpanSA.S - 1) and (SpanSB2.E = SpanSB.E) and (SpanSB2.E >= SpanSA.E)
    and (SpanSA2.S = SpanSA.S) and (SpanSA2.E = SpanSA.E),
    'beta was=' + SpanText(SpanSB) + ' now=' + SpanText(SpanSB2) + ' alpha=' + SpanText(SpanSA2));  // dl:ok duplicate-code@b471 -- REVIEWED 2026-12-07 DTEST5A: the runner repeats the same check block per scenario; the twin mirrors it 1:1 so each id maps to one runner Check
  var SnLn: TArray<Integer>:= FindLines(Src, 'Result := A \* 11');
  pRec.Add(ID_SN2_INSIDE, (Length(SnLn) = 1) and (SnLn[0] >= SpanSB2.S) and (SnLn[0] <= SpanSB2.E), 'lines=' + JoinInts(SnLn));
  var SnRet: TArray<string>:= HoverReturns(Db, 'returns.TBeta.Same', pCwd);
  pRec.Add(ID_SN2_NOADOPT, not ContainsText(SnRet, 'A * 11'), 'returns=' + string.Join(',', SnRet));
  pRec.Add(ID_SN2_OWN, (Length(SnRet) = 0) or ((Length(SnRet) = 1) and SameText(SnRet[0], 'A * 22')), 'returns=' + string.Join(',', SnRet));  // dl:ok duplicate-code@b3ef -- REVIEWED 2026-12-07 DTEST5A: the runner repeats the same check block per scenario; the twin mirrors it 1:1 so each id maps to one runner Check
  T5S5.Eng(['document', '--unit', Tgt, '--db', Db, '--apply'], pCwd);
  var Lines4: TArray<string> := ReadLinesNoPara(Tgt);
  var Bad4: TArray<string>:= [];
  for var L: string in Lines4 do
    if Has(L, '^\s*///') and Has(L, 'Observed:') and Has(L, 'A \* 11') then
      Bad4:= Bad4 + [L];
  pRec.Add(ID_SN2_ONE, Length(Bad4) = 1, string.Join(' | ', Bad4));
end;

{ ---- id registry, runner order ---- }

function AllIds: TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var P: TItem in HostItems do
      L.Add(IdSpan(P.N, P.B));
    L.Add(ID_TWICE_IDX);
    L.Add(ID_TWICE_IN);
    for var P: TItem in MutPreItems do
      L.Add(IdSpan(P.N, P.B));
    L.Add(ID_ML_PRE);
    L.Add(ID_OL_PRE);
    L.Add(ID_NC_PRE);
    L.Add(ID_DC_PRE);
    L.Add(ID_IP_PRE);
    for var P: TItem in ProcVarItems do
      L.Add(IdProcVar(P.N, P.B));
    L.Add(ID_SN_TWO);
    L.Add(ID_SN_ADJ);
    for var P: TItem in NotCodeItems do
      L.Add(IdSpan(P.N, P.B));
    for var Nm: string in Names21 do
      L.Add(IdResolved(Nm));
    for var P: TItem in SamePair do
      L.Add(IdResolved(P.A));
    L.Add(ID_CTRL19);
    for var Nm: string in Control19 do
      L.Add(IdCtl(Nm));
    for var P: TItem in MutItems do
    begin
      L.Add(IdMut1(P.N, P.B));
      L.Add(IdMut2(P.N));
      L.Add(IdMut3(P.N, P.A));
    end;
    L.AddRange([ID_ML_NONE, ID_ML_TYPE, ID_UNBAL, ID_OL_EXACT, ID_OL_LEAK, ID_NEST_ANON, ID_NEST_LOCAL]);
    for var Leak: string in Leaks do
      L.Add(IdLeak(Leak));
    L.AddRange([ID_GUARD_IP, ID_GUARD_PL, ID_GUARD_LT, ID_CALLS_ANON, ID_CALLS_IP, ID_CALLS_ANY, ID_CALLS_KW]);
    for var P: TItem in BaseItems do
      L.Add(IdBase(P.N, P.B, P.A));
    L.AddRange([ID_NC_INC, ID_NC_PAREN, ID_NC_STR, ID_NC_SELF, ID_NC_SELF_BLK, ID_NC_NESTED, ID_MEM_WRITTEN, ID_MEM_NOOBS, ID_MEM_TYPE]);
    for var F: string in MemberFields do
      L.Add(IdMem(F));
    L.AddRange([ID_HOVER_A, ID_HOVER_P, ID_IDEMP, ID_ASCII]);
    for var P: TItem in LagItems do
    begin
      L.Add(IdLagA(P.N));
      L.Add(IdLagB(P.N, P.C));
      L.Add(IdLagC(P.N));
      L.Add(IdLagD(P.N));
      L.Add(IdLagE(P.N, WantLead(P.N)));
      L.Add(IdLagF(P.N, P.D, P.C));
    end;
    L.Add(IdLagMask('AnonHost', 'AInner.Beta'));
    L.Add(IdLagMask('LocalHost', 'X * 5'));
    L.Add(ID_FGN_ADJ);
    for var P: TItem in ForeignControls do
      L.Add(IdFgnCtl(P.N, P.A));
    L.AddRange([ID_FGN_UPD, ID_FGN_READS, ID_FGN_INSIDE, ID_FGN_NOADOPT, ID_FGN_NONE, ID_FGN_ONE, ID_SN2_ADJ, ID_SN2_HOLE]);
    for var P: TItem in SameControls do
      L.Add(IdSnCtl(P.N, P.A));
    L.AddRange([ID_SN2_UPD, ID_SN2_READS, ID_SN2_INSIDE, ID_SN2_NOADOPT, ID_SN2_OWN, ID_SN2_ONE]);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

procedure TDLT5as5ReturnsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5as5returns');
  try
    var Cwd: string:= TPath.Combine(Work, 'cwd');
    TDirectory.CreateDirectory(Cwd);
    ScenarioMain(FRec, Work, Cwd);
    ScenarioLag(FRec, Work, Cwd);
    ScenarioForeign(FRec, Work, Cwd);
    ScenarioSameName(FRec, Work, Cwd);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5ReturnsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5ReturnsTest.ReturnsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('ReturnsCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5as5ReturnsTest);

end.
