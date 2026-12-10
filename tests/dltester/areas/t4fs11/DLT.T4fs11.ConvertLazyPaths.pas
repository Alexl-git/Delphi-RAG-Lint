unit DLT.T4fs11.ConvertLazyPaths;

/// <summary>Twin of run_convert_lazy_paths.ps1: convert-validate / convert-apply / convert-reemit resolve every rule path and every dotted .dfm path SEGMENT BY SEGMENT against a per-class member cache (no property tree, no depth cap): A depth is no limit, B private never resolves (an UNREACHABLE warning, proptree hides private members), C a path through a referenced component fails in convert-apply only, D ruling R8 on the .dfm surface, K ruling R11 (private redeclarations shadow), U unreachable rules are skipped and reported by apply/1 and reemit, M #mapping branch order, E resolved defaults, F owned-part recursion, G classes_built, H reemit golden bytes; plus the real-book arm R1..R3.</summary>
/// <remarks>Twin of run_convert_lazy_paths.ps1, check for check: 42 labels of the default run plus the five real-book labels (R1a, R1b, R2a, R2b, R3). The real-book arm is the runner's -RealBook switch: the twin runs it when the environment variable DLT_T4F_REALBOOK is 1 and the library DB is present (a scratch copy of it, TT3s5bLib; the runner is given a copy too); R3 additionally needs DLT_T4F_OLDDUMPDIR naming the old engine's proptree dumps, exactly as -OldDumpDir. Without the switch those labels are SKIPPED as the runner skips them. The fixture is written verbatim from the runner (DLT.T4fs11.LazyFixtures); every engine call is a spawned private-engine process on a scratch DB. Category t4fs11.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_lazy_paths.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11ConvertLazyPathsTest = class
  strict private
    FRec: TC4Rec;
    FSkip: TList<string>;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LazyPathsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Diagnostics,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs11.H2Common,
  DLT.T4fs11.LazyFixtures;

const
  Ids: array[0..46] of string = (
    'V the fixture index was built',
    'B6 Secret.Typo: UNREACHABLE naming Secret (the tail past a private member is not checked)',
    'A1 a 4-segment path validates',
    'A2 a 9-segment path validates with no --depth (old engine: not found at depth 6)',
    'A3 control: a 9-segment path with a bogus leaf fails',
    'B1 a path to a PRIVATE property warns (stdout), exit 0, OK -- not "not found"',
    'B4 NOT-FOUND control, FROM side: a misspelled member is still an error (exit 1)',
    'B5 NOT-FOUND control, TO side: a misspelled member is still an error (exit 1)',
    'B2 proptree lists no private member (Secret, FP1, FSecret gone; P1 kept)',
    'B3 proptree still lists the protected and public members (ProtPart, Items, PubLeaf)',
    'C1 convert-apply: Conn.Params.Name (through a TComponent reference) is not found',
    'C2 convert-validate (references expanded, as before): it validates',
    'C3 control: the reference itself (Conn) is a leaf and resolves',
    'D1 a public class-typed hop to a published leaf (Items.Name) passes',
    'D2 a public LEAF on the .dfm surface warns (unreachable), exit 0',
    'D3 a protected hop on the .dfm surface warns, naming the hop, exit 0',
    'D4 NOT-FOUND wins: a protected hop to a misspelled leaf is an error, not a warning',
    'K1 proptree TShDesc: neither Color nor FPubF (the private redeclarations shadow the ancestor''s)',
    'K2 positive control: proptree TShBase lists Color and the public field FPubF',
    'K3 R11 property: a path to the shadowed Color warns, naming the DESCENDANT''s private member',
    'K4 R11 FIELD: a path to the shadowed public field warns, naming the DESCENDANT''s private field',
    'K5 control: on TShBase the same field is the ancestor''s PUBLIC field (a public leaf on the .dfm surface)',
    'U1 convert-apply --format json: exit 0, ok=true, the unit still converts (src1), stdout is ONE JSON document',
    'U2 apply/1 unreachable[]: 2 objects, keys EXACTLY line,path,member,visibility,class,reason,message',
    'U3 unreachable[] values: line 2 Secret private in TLazySrc; line 3 PubTo public in TUnrDst; reason=unreachable; message = the text line',
    'U4 apply/1 warnings[] stays an array of STRINGS and carries each unreachable message',
    'U5 items[] mirrors them as kind rule-path-unreachable (field warnings, rule_line)',
    'U6 the reachable rule on line 4 still ran (Shade default 3 carried to Title)',
    'U7 text mode: exit 0; each warning is a line on STDOUT; the skipped #default wrote nothing (no PubTo in the plan)',
    'U8 convert-reemit skips the unreachable #default (no PubTo) and lists it in unreachable[]; Title = 7 still carried',
    'M1 branch 1 matches: its REACHABLE target is set (A = 11), the unreachable one is not (no PubT), and #else does NOT fire (no C)',
    'M2 control: branch 2 still matches its own value (B = 22), nothing else',
    'M3 unreachable #when SOURCE: the WHOLE mapping is skipped -- no branch, NO #else (no A, no C); warned naming PKind',
    'M4 shared mapping, JSON: exit 0; exactly ONE unreachable record, naming block 2''s class (LibLazy.TMapDst2) only',
    'M5 shared mapping, dry-run plan: block 1 still applies it (m1 gets A = 5); block 2 does not (m2 has no A)',
    'E1 dry run ok',
    'E2 resolved_defaults names P1.P2.Leaf2 -> Deep = 5',
    'G1 apply/1 has no trees_built key',
    'G2 apply/1 classes_built = 4 (TLazySrc, TP1, TP2, TLazyDst)',
    'F1 the parent carries its own absent default (Hue = 3, at the parent''s indent)',
    'F2 the owned part gets NO Hue -- not answered from the parent''s class',
    'H1 convert-reemit output equals the old engine''s, properties ahead of the nested part (1.25.1)',
    'R1a TQuery block (unedited): < 30 s; exit 0, NO errors, exactly 4 unreachable warnings on the FieldOptions.* links (protected in TDataSet; owner ruling T2h)',
    'R1b TQuery block without the R8-rejected links: exit 0 in < 30 s',
    'R2a whole book (unedited): < 60 s; exit 0, ok=true, qry1 converted, 0 rule errors, exactly 16 unreachable warnings on the R8 lines',
    'R2b whole book without the R8-rejected links: exit 0, ok=true, qry1 converted, < 60 s',
    'R3 every book path: new found/not-found == old depth-6/4/2 tree minus private, under R8');
  FirstRealId = 42;
  OldDumpId = 46;
  Hdr = '#convert LibLazy.TLazySrc -> LibLazy.TLazyDst, LibLazy';
  UHdr = '#convert LibLazy.TLazySrc -> LibLazy.TUnrDst, LibLazy';
  MHdr = '#convert LibLazy.TMapSrc -> LibLazy.TMapDst, LibLazy';
  FromSrc = 'LibLazy.TLazySrc';
  ToDst = 'LibLazy.TLazyDst';
  R8Rejected: array[0..15] of Integer = (287, 288, 289, 290, 390, 391, 392, 393, 496, 497, 498, 499, 500, 501, 502, 503);
  FieldOptWarnings = 4;
  UnreachableCount = 16;
  ThirtySec = 30;
  SixtySec = 60;
  MsPerSec = 1000;
  UKeys = 'class,line,member,message,path,reason,visibility';

type
  TRes = record
    Code: Integer;
    Out: string;
  end;

  TLazyRun = class
  strict private
    FFx: TC4Fx;
    FDb: string;
    FOwn: TObjectList<TJSONValue>;
  public
    /// <summary>Creates the helper over the scratch folder.</summary>
    /// <param name="pFx">Scratch folder (caller owns).</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>Frees parsed JSON.</summary>
    destructor Destroy; override;
    /// <summary>Scratch index DB path.</summary>
    property Db: string read FDb write FDb;
    /// <summary>Runs the engine; merged or stdout-only output.</summary>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pOutOnly">True keeps stdout only (2&gt;$null).</param>
    /// <returns>Exit code and output.</returns>
    function Eng(const pArgs: array of string; pOutOnly: Boolean): TRes;
    /// <summary>The runner's Json: first brace to last brace, parsed, owned here.</summary>
    /// <param name="pText">Output.</param>
    /// <returns>The value or nil.</returns>
    function Js(const pText: string): TJSONValue;
    /// <summary>Writes a rule book and returns its path.</summary>
    /// <param name="pName">File name.</param>
    /// <param name="pBody">Body with LF line ends.</param>
    /// <returns>The path.</returns>
    function Book(const pName, pBody: string): string;
    /// <summary>convert-validate, merged output.</summary>
    /// <param name="pRules">Rule book.</param>
    /// <param name="pFrom">From class.</param>
    /// <param name="pTo">To class.</param>
    /// <returns>Result.</returns>
    function Validate(const pRules: string; const pFrom: string = FromSrc; const pTo: string = ToDst): TRes;
    /// <summary>convert-validate, stdout only.</summary>
    /// <param name="pRules">Rule book.</param>
    /// <param name="pFrom">From class.</param>
    /// <param name="pTo">To class.</param>
    /// <returns>Result.</returns>
    function ValidateOut(const pRules: string; const pFrom: string = FromSrc; const pTo: string = ToDst): TRes;
    /// <summary>convert-apply on LazyForm.pas (json: stdout only; else merged).</summary>
    /// <param name="pRules">Rule book.</param>
    /// <param name="pJson">True adds --format json.</param>
    /// <returns>Result.</returns>
    function Apply(const pRules: string; pJson: Boolean): TRes;
    /// <summary>convert-reemit, stdout only.</summary>
    /// <param name="pDfm">Block file.</param>
    /// <param name="pRules">Rule book.</param>
    /// <param name="pFrom">From class.</param>
    /// <param name="pTo">To class.</param>
    /// <returns>Result with the raw output.</returns>
    function Reemit(const pDfm, pRules, pFrom, pTo: string): TRes;
    /// <summary>The paths of a proptree --json run.</summary>
    /// <param name="pQname">Class.</param>
    /// <param name="pJ">Receives the parsed JSON (may be nil).</param>
    /// <returns>The member paths.</returns>
    function PropPaths(const pQname: string; out pJ: TJSONValue): TArray<string>;
  end;

  TPathCheck = record
    Line: Integer;
    Side: string;
    Path: string;
    Blocks: TArray<Integer>;
  end;

constructor TLazyRun.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FOwn:= TObjectList<TJSONValue>.Create(True);
end;

destructor TLazyRun.Destroy;
begin
  FOwn.Free;
  inherited;
end;

function TLazyRun.Eng(const pArgs: array of string; pOutOnly: Boolean): TRes;
begin
  var R: TDLProcResult:= TT3.Go(FFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Out:= (if pOutOnly then R.StdOut else R.Both);
end;

function TLazyRun.Js(const pText: string): TJSONValue;
begin
  Result:= TH2.JsonOf(pText);
  if Result <> nil then
    FOwn.Add(Result);
end;

function TLazyRun.Book(const pName, pBody: string): string;
begin
  FFx.Put(pName, pBody);
  Result:= FFx.P(pName);
end;

function TLazyRun.Validate(const pRules, pFrom, pTo: string): TRes;
begin
  Result:= Eng(['convert-validate', '--rules', pRules, '--from', pFrom, '--to', pTo, '--db', FDb], False);
end;

function TLazyRun.ValidateOut(const pRules, pFrom, pTo: string): TRes;
begin
  Result:= Eng(['convert-validate', '--rules', pRules, '--from', pFrom, '--to', pTo, '--db', FDb], True);
end;

function TLazyRun.Apply(const pRules: string; pJson: Boolean): TRes;  // dl:ok boolean-flag-parameter@0441 -- REVIEWED 2026-12-09 DTEST4F: the runner's json switch of Apply: a two-way choice named at every call site
begin
  var A: TArray<string>:= ['convert-apply', '--unit', FFx.P('fx\LazyForm.pas'), '--rules', pRules, '--db', FDb];
  if pJson then
    A:= A + ['--format', 'json'];
  Result:= Eng(A, pJson);
end;

function TLazyRun.Reemit(const pDfm, pRules, pFrom, pTo: string): TRes;
begin
  Result:= Eng(['convert-reemit', '--from-block', pDfm, '--rules', pRules, '--from', pFrom, '--to', pTo, '--db', FDb], True);
end;

function TLazyRun.PropPaths(const pQname: string; out pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  pJ:= Js(Eng(['proptree', '--qname', pQname, '--refs-as-leaves', '--no-write-back', '--json', '--db', FDb], True).Out);
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('properties'));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      Result:= Result + [TH2.Str(E, 'path')];
end;

function Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

function UnrMsg(pLine: Integer; const pPath, pMember, pVis, pCls: string): string;
begin
  Result:= Format('line %d: warning: %s: %s is %s in %s; never applied unless a descendant class changes its visibility', [pLine, pPath, pMember, pVis, pCls]);
end;

function HasLine(const pOut, pLine: string): Boolean;
begin
  var N: Integer:= 0;
  for var L: string in TH2.Lines(pOut) do
    if L.Trim = pLine then
      Inc(N);
  Result:= N = 1;
end;

function IsOk(pJ: TJSONValue): Boolean;
begin
  Result:= (pJ <> nil) and (pJ.FindValue('ok') is TJSONTrue);
end;

function Items(pJ: TJSONValue; const pKey: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E]
  else if (V <> nil) and (V is not TJSONNull) then
    Result:= [V];
end;

function CountWhere(pJ: TJSONValue; const pKey, pField, pValue: string): Integer;
begin
  Result:= 0;
  for var E: TJSONValue in Items(pJ, pKey) do
    if SameText(TH2.Str(E, pField), pValue) then
      Inc(Result);
end;

function Dfm(pJ: TJSONValue): string;
begin
  Result:= (if pJ = nil then '' else TH2.Str(pJ, 'dfm'));
end;

function KeySet(pE: TJSONValue): string;
begin
  var K: TArray<string>:= nil;
  if pE is TJSONObject then
    for var P: TJSONPair in TJSONObject(pE) do
      K:= K + [P.JsonString.Value];
  TArray.Sort<string>(K, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  Result:= string.Join(',', K);
end;

function Cat(const pHead: array of string; const pMid: TArray<string>; const pLast: array of string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pHead do
    Result:= Result + [S];
  Result:= Result + pMid;
  for var S: string in pLast do
    Result:= Result + [S];
end;

function MakeCheck(pLine: Integer; const pSide, pPath: string; const pBlocks: TArray<Integer>): TPathCheck;
begin
  Result.Line:= pLine;
  Result.Side:= pSide;
  Result.Path:= pPath;
  Result.Blocks:= pBlocks;
end;

function InR8(pLine: Integer): Boolean;
begin
  Result:= False;
  for var N: Integer in R8Rejected do
    if N = pLine then
      Exit(True);
end;

function R8Stripped(const pSrc: TArray<string>; pFirst: Integer): string;
begin
  var Res: TArray<string>:= nil;
  for var K: Integer:= 0 to High(pSrc) do
    Res:= Res + [(if InR8(pFirst + K) then '// R8-rejected: ' + pSrc[K] else pSrc[K])];
  Result:= string.Join(#10, Res);
end;

function OldFound(pMap: TDictionary<string, TJSONObject>; const pPath: string; pRaw: Boolean): Boolean;  // dl:ok boolean-flag-parameter@a9d1 -- REVIEWED 2026-12-09 DTEST4F: the runner's OldFound / OldFoundRaw pair as one routine with a named switch
begin
  var Segs: TArray<string>:= pPath.Split(['.']);
  for var K: Integer:= 1 to Length(Segs) do
  begin
    var Key: string:= '';
    for var I: Integer:= 0 to K - 1 do
      Key:= Key + (if I > 0 then '.' else '') + Segs[I];
    var N: TJSONObject:= nil;
    if not pMap.TryGetValue(Key.ToLower, N) then
      Exit(False);
    var Vis: string:= TH2.Str(N, 'visibility');
    if SameText(Vis, 'private') then
      Exit(False);
    if pRaw then
      Continue;
    if not SameText(TH2.Str(N, 'member_kind'), 'property') then
      Exit(False);
    if K = Length(Segs) then
      Exit(SameText(Vis, 'published'));
    var ClassTyped: Boolean:= N.FindValue('is_class_typed') is TJSONTrue;
    if not (SameText(Vis, 'published') or (SameText(Vis, 'public') and ClassTyped)) then
      Exit(False);
  end;
  Result:= pRaw;
end;

procedure RealBookArm(pRun: TLazyRun; pFx: TC4Fx; pRec: TC4Rec; const pLib, pOldDump: string);  // dl:ok method-too-long@3da3, cyclomatic-complexity@bc87, cognitive-complexity@e397 -- REVIEWED 2026-12-09 DTEST4F: the runner's whole real-book arm (R1..R3) ported in order, one sequential script
begin
  pFx.Put('real\QryUnit.pas', QryUnitPas);
  pFx.Put('real\QryUnit.dfm', QryUnitDfm);
  var Qdb: string:= TT4fDb.Guard(pFx.P('real\qry.sqlite'));
  TT3.Go(pFx, ['index', pFx.P('real'), '--db', Qdb]);
  var DbArgs: TArray<string>:= ['--db', Qdb, '--db', pLib];
  var BookPath: string:= TDLPaths.Repo('convrules\BDE-to-FireDAC.rules');
  var Lines: TArray<string>:= TH2.Lines(TFile.ReadAllText(BookPath, TEncoding.ASCII));
  var Unit_: string:= pFx.P('real\QryUnit.pas');

  // R1: the book's TQuery block alone
  var Start: Integer:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if TH2.Match(Lines[I], '^#convert Bde\.DBTables\.TQuery ') then
    begin
      Start:= I;
      Break;
    end;
  var Fin: Integer:= Start + 1;
  while (Fin < Length(Lines)) and not TH2.Match(Lines[Fin], '^#convert ') do
    Inc(Fin);
  var Blk: TArray<string>:= Copy(Lines, Start, Fin - Start);
  var Qb: string:= pRun.Book('real\tquery-block.rules', string.Join(#10, Blk));
  var SW: TStopwatch:= TStopwatch.StartNew;
  var R: TRes:= pRun.Eng(Cat(['convert-validate', '--rules', Qb, '--from', 'Bde.DBTables.TQuery', '--to', 'FireDAC.Comp.Client.TFDQuery'], DbArgs, []), False);
  var Secs: Double:= SW.ElapsedMilliseconds / MsPerSec;
  var ErrN: Integer:= 0;
  for var L: string in TH2.Lines(R.Out) do
    if TH2.Match(L, '^\s*line \d+: ') and not TH2.Match(L, 'warning:') then
      Inc(ErrN);
  var WlN: Integer:= TH2.CountLines(R.Out, '^line \d+: warning: FieldOptions\.\S+: FieldOptions is protected in Data\.DB\.TDataSet; never applied unless a descendant class changes its visibility$');
  pRec.Add(Ids[FirstRealId], (R.Code = 0) and (Secs < ThirtySec) and (ErrN = 0) and (WlN = FieldOptWarnings) and (TH2.CountLines(R.Out, 'warning: .* never applied unless') = FieldOptWarnings), R.Out);
  var Qb2: string:= pRun.Book('real\tquery-block-r8.rules', R8Stripped(Blk, Start + 1));
  SW:= TStopwatch.StartNew;
  R:= pRun.Eng(Cat(['convert-validate', '--rules', Qb2, '--from', 'Bde.DBTables.TQuery', '--to', 'FireDAC.Comp.Client.TFDQuery'], DbArgs, []), False);
  Secs:= SW.ElapsedMilliseconds / MsPerSec;
  pRec.Add(Ids[FirstRealId + 1], (R.Code = 0) and (Secs < ThirtySec), R.Out);

  // R2: the whole book, convert-apply dry run
  SW:= TStopwatch.StartNew;
  R:= pRun.Eng(Cat(['convert-apply', '--unit', Unit_, '--rules', BookPath], DbArgs, ['--format', 'json']), True);
  Secs:= SW.ElapsedMilliseconds / MsPerSec;
  var Aj: TJSONValue:= pRun.Js(R.Out);
  var Distinct: TDictionary<Integer, Boolean>:= TDictionary<Integer, Boolean>.Create;
  try
    var BadReason: Integer:= 0;
    for var E: TJSONValue in Items(Aj, 'unreachable') do
    begin
      Distinct.AddOrSetValue(StrToIntDef(TH2.Str(E, 'line'), -1), True);
      if not SameText(TH2.Str(E, 'reason'), 'unreachable') or not SameText(TH2.Str(E, 'visibility'), 'protected') then
        Inc(BadReason);
    end;
    var SameSet: Boolean:= Distinct.Count = Length(R8Rejected);
    for var N: Integer in R8Rejected do
      if not Distinct.ContainsKey(N) then
        SameSet:= False;
    var WarnN: Integer:= 0;
    for var E: TJSONValue in Items(Aj, 'warnings') do
      if (E is TJSONString) and TH2.Match(TJSONString(E).Value, '^line \d+: warning: .* never applied unless') then
        Inc(WarnN);
    var QryN: Integer:= 0;
    for var E: TJSONValue in Items(Aj, 'converted') do
      if (E is TJSONString) and TH2.Match(TJSONString(E).Value, '^qry1: TQuery -> TFDQuery') then
        Inc(QryN);
    pRec.Add(Ids[FirstRealId + 2], (R.Code = 0) and IsOk(Aj) and (Secs < SixtySec) and (TH2.Cnt(Aj, 'rule_errors') = 0) and (TH2.Cnt(Aj, 'unreachable') = UnreachableCount) and SameSet and  // dl:ok boolean-expression-complexity@68d6 -- REVIEWED 2026-12-09 DTEST4F: the runner's own single Check condition, ported 1:1
      (BadReason = 0) and (WarnN = UnreachableCount) and (QryN = 1), R.Out);
  finally
    Distinct.Free;
  end;
  var Bk2: string:= pRun.Book('real\BDE-to-FireDAC-r8.rules', R8Stripped(Lines, 1));
  SW:= TStopwatch.StartNew;
  R:= pRun.Eng(Cat(['convert-apply', '--unit', Unit_, '--rules', Bk2], DbArgs, ['--format', 'json']), True);
  Secs:= SW.ElapsedMilliseconds / MsPerSec;
  Aj:= pRun.Js(R.Out);
  var Qry2: Integer:= 0;
  for var E: TJSONValue in Items(Aj, 'converted') do
    if (E is TJSONString) and TH2.Match(TJSONString(E).Value, '^qry1: TQuery -> TFDQuery') then
      Inc(Qry2);
  pRec.Add(Ids[FirstRealId + 3], (R.Code = 0) and IsOk(Aj) and (Qry2 = 1) and (Secs < SixtySec), R.Out);

  // R3: per-path equivalence with the old engine's trees
  if (pOldDump = '') or not TDirectory.Exists(pOldDump) then
    Exit;
  var Txt: string:= pRun.Eng(Cat(['convert-apply', '--unit', Unit_, '--rules', BookPath], DbArgs, []), False).Out;
  var NewMiss: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Warned: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var WarnGroups: TObjectDictionary<string, TList<Boolean>>:= TObjectDictionary<string, TList<Boolean>>.Create([doOwnsValues]);
  var Trees: TObjectDictionary<string, TDictionary<string, TJSONObject>>:= TObjectDictionary<string, TDictionary<string, TJSONObject>>.Create([doOwnsValues]);
  var Parsed: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  var NoDump: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var M: TMatch in TRegEx.Matches(Txt, '^\s*line (\d+): (?:link|default|mapping \S+) (?:#when path|target path|ToPath|FromPath) not found in --(from|to) tree: (.+?)(?: \(#convert line \d+:.*\))?\s*$', [roMultiLine]) do
      NewMiss.AddOrSetValue(M.Groups[1].Value + '|' + M.Groups[2].Value + '|' + M.Groups[3].Value, True);
    for var M: TMatch in TRegEx.Matches(Txt, '^\s*line (\d+): warning: (\S+): \S+ is \S+(?: \S+)? in \S+; never applied unless', [roMultiLine]) do
      Warned.AddOrSetValue(M.Groups[1].Value + '|' + M.Groups[2].Value, True);
    var OldTree: TFunc<string, TDictionary<string, TJSONObject>>:=
      function(pQ: string): TDictionary<string, TJSONObject>
      begin
        if Trees.TryGetValue(pQ, Result) then
          Exit;
        Result:= nil;
        for var Tag: string in ['d6', 'd4', 'd2'] do
        begin
          var F: string:= TPath.Combine(pOldDump, pQ + '.' + Tag + '.json');
          if TFile.Exists(F) and (TFile.GetSize(F) > 0) then
          begin
            var Js: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(F));
            if Js = nil then
              Continue;
            Parsed.Add(Js);
            Result:= TDictionary<string, TJSONObject>.Create;
            for var Nd: TJSONValue in Items(Js, 'properties') do
              if (Nd is TJSONObject) and not Result.ContainsKey(TH2.Str(Nd, 'path').ToLower) then
                  Result.Add(TH2.Str(Nd, 'path').ToLower, TJSONObject(Nd));
            Break;
          end;
        end;
        Trees.Add(pQ, Result);
      end;
    var BlockFrom: TDictionary<Integer, string>:= TDictionary<Integer, string>.Create;
    var BlockTo: TDictionary<Integer, string>:= TDictionary<Integer, string>.Create;
    var Applies: TDictionary<string, TArray<Integer>>:= TDictionary<string, TArray<Integer>>.Create;
    var LineBlock: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
    var Checks: TList<TPathCheck>:= TList<TPathCheck>.Create;
    try
      var Block: Integer:= 0;
      for var I: Integer:= 0 to High(Lines) do
      begin
        var Ln: string:= Lines[I].Trim;
        var M: TMatch:= TRegEx.Match(Ln, '^#convert\s+(\S+)\s*->\s*([^,\s]+)', [roIgnoreCase]);
        if M.Success then
        begin
          Inc(Block);
          BlockFrom.AddOrSetValue(Block, M.Groups[1].Value);
          BlockTo.AddOrSetValue(Block, M.Groups[2].Value);
        end;
        M:= TRegEx.Match(Ln, '^#apply\s+(\S+)', [roIgnoreCase]);
        if M.Success and (Block > 0) then
        begin
          var Cur: TArray<Integer>:= nil;
          Applies.TryGetValue(M.Groups[1].Value.ToLower, Cur);
          Applies.AddOrSetValue(M.Groups[1].Value.ToLower, Cur + [Block]);
        end;
        LineBlock.AddOrSetValue(I + 1, Block);
      end;
      for var I: Integer:= 0 to High(Lines) do
      begin
        var Ln: string:= Lines[I].Trim;
        var No: Integer:= I + 1;
        var B: Integer:= LineBlock[No];
        var M: TMatch:= TRegEx.Match(Ln, '^#link\s+(\S+)\s*<-\s*(\S+)', [roIgnoreCase]);
        if M.Success then
        begin
          if M.Groups[1].Value <> '???' then
          Checks.Add(MakeCheck(No, 'to', M.Groups[1].Value, [B]));
          if M.Groups[2].Value <> '???' then
          Checks.Add(MakeCheck(No, 'from', M.Groups[2].Value, [B]));
          Continue;
        end;
        M:= TRegEx.Match(Ln, '^#default\s+(\S+)\s*=', [roIgnoreCase]);
        if M.Success then
        begin
          Checks.Add(MakeCheck(No, 'to', M.Groups[1].Value, [B]));
          Continue;
        end;
        M:= TRegEx.Match(Ln, '^#mapping\s+(\S+)\s+#(when|else)\b(.*)$', [roIgnoreCase]);
        if M.Success then
        begin
          var Name: string:= M.Groups[1].Value;
          var Kind: string:= M.Groups[2].Value;
          var Rest: string:= M.Groups[3].Value;
          var Bs: TArray<Integer>:= nil;
          if not Applies.TryGetValue(Name.ToLower, Bs) then
            Bs:= (if B > 0 then [B] else nil);
          var W: TMatch:= TRegEx.Match(Rest, '^\s*(\S+)\s*=', [roIgnoreCase]);
          if SameText(Kind, 'when') and W.Success then
          Checks.Add(MakeCheck(No, 'from', W.Groups[1].Value, Bs));
          var Ar: TMatch:= TRegEx.Match(Rest, '->\s*(.+)$', [roIgnoreCase]);
          if Ar.Success then
            for var SetS: string in Ar.Groups[1].Value.Split([',']) do
            begin
              var T: TMatch:= TRegEx.Match(SetS.Trim, '^(\S+)', [roIgnoreCase]);
              if T.Success then
              Checks.Add(MakeCheck(No, 'to', T.Groups[1].Value, Bs));
            end;
        end;
      end;
      var Agree: Integer:= 0;
      var Disagree: Integer:= 0;
      var DisText: string:= '';
      for var C: TPathCheck in Checks do
        for var Bb: Integer in C.Blocks do
        begin
          var Q: string:= '';
          if SameText(C.Side, 'from') then
            BlockFrom.TryGetValue(Bb, Q)
          else
            BlockTo.TryGetValue(Bb, Q);
          var Map: TDictionary<string, TJSONObject>:= OldTree(Q);
          if Map = nil then
          begin
            NoDump.AddOrSetValue(Q, True);
            Continue;
          end;
          var Old: Boolean:= OldFound(Map, C.Path, False);
          var Wk: string:= IntToStr(C.Line) + '|' + C.Path;
          if Warned.ContainsKey(Wk) then
          begin
            if not WarnGroups.ContainsKey(Wk) then
              WarnGroups.Add(Wk, TList<Boolean>.Create);
            WarnGroups[Wk].Add(Old);
            Continue;
          end;
          var Nw: Boolean:= not NewMiss.ContainsKey(IntToStr(C.Line) + '|' + C.Side + '|' + C.Path);
          if Old = Nw then
            Inc(Agree)
          else
          begin
            Inc(Disagree);
            DisText:= DisText + Format('line %d %s %s in %s : old=%s new=%s | ', [C.Line, C.Side, C.Path, Q, BoolToStr(Old, True), BoolToStr(Nw, True)]);  // dl:ok concat-in-loop@5b4a -- REVIEWED 2026-12-09 DTEST4F: a handful of disagreement lines at most; kept as the runner builds them
          end;
        end;
      for var Wk: string in WarnGroups.Keys do
      begin
        var AnyFalse: Boolean:= False;
        for var V: Boolean in WarnGroups[Wk] do
          if not V then
            AnyFalse:= True;
        if AnyFalse then
          Inc(Agree)
        else
        begin
          Inc(Disagree);
          DisText:= DisText + 'warned ' + Wk + ' but the old tree passes R8 on every side | ';
        end;
      end;
      pRec.Add(Ids[OldDumpId], (Disagree = 0) and (Agree > 0) and (NoDump.Count = 0), DisText);
    finally
      Checks.Free;
      LineBlock.Free;
      Applies.Free;
      BlockTo.Free;
      BlockFrom.Free;
    end;
  finally
    NoDump.Free;
    Parsed.Free;
    Trees.Free;
    WarnGroups.Free;
    Warned.Free;
    NewMiss.Free;
  end;
end;

procedure TDLT4fs11ConvertLazyPathsTest.SetupFixture;  // dl:ok cyclomatic-complexity@652b, cognitive-complexity@610b -- REVIEWED 2026-12-09 DTEST4F: the runner's whole fixed script ported in order, one sequential SetupFixture
begin
  FRec:= TC4Rec.Create;
  FSkip:= TList<string>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-lazypaths');
  var Run: TLazyRun:= TLazyRun.Create(Fx);
  try
    Fx.Put('fx\LibLazy.pas', LibLazyPas);
    Fx.Put('fx\LazyForm.pas', LazyFormPas);
    Fx.Put('fx\MapForm.pas', MapFormPas);
    Fx.Put('fx\MapForm.dfm', MapFormDfm);
    Fx.Put('fx\LazyForm.dfm', LazyFormDfm);
    Run.Db:= TT4fDb.Guard(Fx.P('fx.sqlite'));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Run.Db]);
    FRec.Add(Ids[0], (Ix.ExitCode = 0) and TFile.Exists(Run.Db), 'exit=' + IntToStr(Ix.ExitCode) + '; ' + Ix.Both);
    var J: TJSONValue;
    var R: TRes;

    // ---- R15: a path INTO a private member stops there
    R:= Run.ValidateOut(Run.Book('privtail.rules', '#link Title <- Secret.Typo'#10));
    FRec.Add(Ids[1], (R.Code = 0) and HasLine(R.Out, UnrMsg(1, 'Secret.Typo', 'Secret', 'private', FromSrc)), R.Out);

    // ---- A: depth is no limit
    R:= Run.Validate(Run.Book('a4.rules', '#link Title <- P1.P2.P3.Leaf3'#10));
    FRec.Add(Ids[2], (R.Code = 0) and TH2.Match(R.Out, '(?m)^OK'), R.Out);
    R:= Run.Validate(Run.Book('a9.rules', '#link Title <- P1.P2.P3.P4.P5.P6.P7.P8.Leaf'#10));
    FRec.Add(Ids[3], (R.Code = 0) and TH2.Match(R.Out, '(?m)^OK'), R.Out);
    R:= Run.Validate(Run.Book('a9bad.rules', '#link Title <- P1.P2.P3.P4.P5.P6.P7.P8.NoLeaf'#10));
    FRec.Add(Ids[4], (R.Code = 1) and TH2.Match(R.Out, 'link FromPath not found in --from tree: P1\.P2\.P3\.P4\.P5\.P6\.P7\.P8\.NoLeaf'), R.Out);

    // ---- B: private never resolves
    R:= Run.ValidateOut(Run.Book('priv.rules', '#link Title <- Secret'#10));
    FRec.Add(Ids[5], (R.Code = 0) and HasLine(R.Out, UnrMsg(1, 'Secret', 'Secret', 'private', FromSrc)) and TH2.Match(R.Out, '(?m)^OK') and not TH2.Match(R.Out, 'not found'), R.Out);
    R:= Run.Validate(Run.Book('nf-from.rules', '#link Title <- Secrett'#10));
    FRec.Add(Ids[6], (R.Code = 1) and TH2.Match(R.Out, 'link FromPath not found in --from tree: Secrett') and not TH2.Match(R.Out, 'warning:'), R.Out);
    R:= Run.Validate(Run.Book('nf-to.rules', '#link Titel <- Shade'#10));
    FRec.Add(Ids[7], (R.Code = 1) and TH2.Match(R.Out, 'link ToPath not found in --to tree: Titel') and not TH2.Match(R.Out, 'warning:'), R.Out);
    var Paths: TArray<string>:= Run.PropPaths(FromSrc, J);
    var PrivN: Integer:= CountWhere(J, 'properties', 'visibility', 'private');
    FRec.Add(Ids[8], (J <> nil) and Has(Paths, 'P1') and not Has(Paths, 'Secret') and not Has(Paths, 'FP1') and not Has(Paths, 'FSecret') and (PrivN = 0), string.Join(',', Paths));  // dl:ok boolean-expression-complexity@b53e -- REVIEWED 2026-12-09 DTEST4F: the runner's own single Check condition, ported 1:1
    FRec.Add(Ids[9], Has(Paths, 'ProtPart') and Has(Paths, 'Items') and Has(Paths, 'PubLeaf'), string.Join(',', Paths));

    // ---- C: a path through a referenced component
    R:= Run.Apply(Run.Book('conn.rules', Hdr + #10'#link Name <- Conn.Params.Name'#10), False);
    FRec.Add(Ids[10], (R.Code = 1) and TH2.Match(R.Out, 'line 2: link FromPath not found in --from tree: Conn\.Params\.Name'), R.Out);
    R:= Run.Validate(Run.Book('connv.rules', '#link Name <- Conn.Params.Name'#10));
    FRec.Add(Ids[11], (R.Code = 0) and TH2.Match(R.Out, '(?m)^OK'), R.Out);
    R:= Run.Apply(Run.Book('conn0.rules', Hdr + #10'#link Name <- Conn'#10), False);
    FRec.Add(Ids[12], not TH2.Match(R.Out, 'not found'), R.Out);

    // ---- D: ruling R8 on the .dfm surface
    R:= Run.Validate(Run.Book('coll.rules', '#link Name <- Items.Name'#10));
    FRec.Add(Ids[13], (R.Code = 0) and TH2.Match(R.Out, '(?m)^OK'), R.Out);
    R:= Run.ValidateOut(Run.Book('pub.rules', '#link Title <- PubLeaf'#10));
    FRec.Add(Ids[14], (R.Code = 0) and HasLine(R.Out, UnrMsg(1, 'PubLeaf', 'PubLeaf', 'public', FromSrc)) and not TH2.Match(R.Out, 'not found'), R.Out);
    R:= Run.ValidateOut(Run.Book('prot.rules', '#link Name <- ProtPart.Name'#10));
    FRec.Add(Ids[15], (R.Code = 0) and HasLine(R.Out, UnrMsg(1, 'ProtPart.Name', 'ProtPart', 'protected', FromSrc)) and not TH2.Match(R.Out, 'not found'), R.Out);  // dl:ok duplicate-code@5f8d -- REVIEWED 2026-12-09 DTEST4F: the SetupFixture/TearDown/test-case scaffold every twin fixture repeats by design
    R:= Run.Validate(Run.Book('prot-nf.rules', '#link Name <- ProtPart.Nme'#10));
    FRec.Add(Ids[16], (R.Code = 1) and TH2.Match(R.Out, 'link FromPath not found in --from tree: ProtPart\.Nme') and not TH2.Match(R.Out, 'warning:'), R.Out);

    // ---- K: ruling R11
    var KP: TArray<string>:= Run.PropPaths('LibLazy.TShDesc', J);
    FRec.Add(Ids[17], (J <> nil) and not Has(KP, 'Color') and not Has(KP, 'FPubF'), string.Join(',', KP));
    var BP: TArray<string>:= Run.PropPaths('LibLazy.TShBase', J);
    FRec.Add(Ids[18], Has(BP, 'Color') and Has(BP, 'FPubF'), string.Join(',', BP));
    R:= Run.ValidateOut(Run.Book('r11p.rules', '#link Title <- Color'#10), 'LibLazy.TShDesc', ToDst);
    FRec.Add(Ids[19], (R.Code = 0) and HasLine(R.Out, UnrMsg(1, 'Color', 'Color', 'private', 'LibLazy.TShDesc')), R.Out);
    R:= Run.ValidateOut(Run.Book('r11f.rules', '#link Title <- FPubF'#10), 'LibLazy.TShDesc', ToDst);
    FRec.Add(Ids[20], (R.Code = 0) and HasLine(R.Out, UnrMsg(1, 'FPubF', 'FPubF', 'private', 'LibLazy.TShDesc')), R.Out);
    R:= Run.ValidateOut(Run.Book('r11fb.rules', '#link Title <- FPubF'#10), 'LibLazy.TShBase', ToDst);
    FRec.Add(Ids[21], (R.Code = 0) and HasLine(R.Out, UnrMsg(1, 'FPubF', 'FPubF', 'public', 'LibLazy.TShBase')), R.Out);

    // ---- U: unreachable rules are skipped and reported
    var Ub: string:= Run.Book('unr.rules', UHdr + #10'#link Title <- Secret'#10'#default PubTo = 4'#10'#link Title <- Shade'#10);
    R:= Run.Apply(Ub, True);
    var Uj: TJSONValue:= Run.Js(R.Out);
    var UMsg2: string:= UnrMsg(2, 'Secret', 'Secret', 'private', FromSrc);
    var UMsg3: string:= UnrMsg(3, 'PubTo', 'PubTo', 'public', 'LibLazy.TUnrDst');
    var Conv: Integer:= 0;
    for var C: TJSONValue in Items(Uj, 'converted') do
      if (C is TJSONString) and TH2.Match(TJSONString(C).Value, '^src1: ') then
        Inc(Conv);
    var Outer: string:= R.Out.Trim;
    FRec.Add(Ids[22], (R.Code = 0) and IsOk(Uj) and (Conv = 1) and Outer.StartsWith('{') and Outer.EndsWith('}'), R.Out);
    var Un: TArray<TJSONValue>:= Items(Uj, 'unreachable');
    var BadKeys: Integer:= 0;
    for var E: TJSONValue in Un do
      if not SameText(KeySet(E), UKeys) then
        Inc(BadKeys);
    FRec.Add(Ids[23], (Length(Un) = 2) and (BadKeys = 0), 'unreachable[] keys');
    var U2: TJSONValue:= nil;
    var U3: TJSONValue:= nil;
    var N2: Integer:= 0;
    var N3: Integer:= 0;
    for var E: TJSONValue in Un do
    begin
      if TH2.Str(E, 'line') = '2' then
      begin
        U2:= E;
        Inc(N2);
      end;
      if TH2.Str(E, 'line') = '3' then
      begin
        U3:= E;
        Inc(N3);
      end;
    end;
    FRec.Add(Ids[24], (N2 = 1) and SameText(TH2.Str(U2, 'path'), 'Secret') and SameText(TH2.Str(U2, 'member'), 'Secret') and SameText(TH2.Str(U2, 'visibility'), 'private') and  // dl:ok boolean-expression-complexity@fd6b -- REVIEWED 2026-12-09 DTEST4F: the runner's own single Check condition, ported 1:1
      SameText(TH2.Str(U2, 'class'), FromSrc) and SameText(TH2.Str(U2, 'reason'), 'unreachable') and (TH2.Str(U2, 'message') = UMsg2) and
      (N3 = 1) and SameText(TH2.Str(U3, 'path'), 'PubTo') and SameText(TH2.Str(U3, 'visibility'), 'public') and SameText(TH2.Str(U3, 'class'), 'LibLazy.TUnrDst') and
      (TH2.Str(U3, 'message') = UMsg3), 'unreachable[] values');
    var NonStr: Integer:= 0;
    var Has2: Boolean:= False;
    var Has3: Boolean:= False;
    var WarnCnt: Integer:= 0;
    for var E: TJSONValue in Items(Uj, 'warnings') do
    begin
      Inc(WarnCnt);
      if E is not TJSONString then
        Inc(NonStr)
      else
      begin
        Has2:= Has2 or (TJSONString(E).Value = UMsg2);
        Has3:= Has3 or (TJSONString(E).Value = UMsg3);
      end;
    end;
    FRec.Add(Ids[25], (WarnCnt >= 2) and (NonStr = 0) and Has2 and Has3, 'warnings[]');
    var Mirror: Integer:= 0;
    for var E: TJSONValue in Items(Uj, 'items') do
      if SameText(TH2.Str(E, 'kind'), 'rule-path-unreachable') and SameText(TH2.Str(E, 'field'), 'warnings') and ((TH2.Str(E, 'rule_line') = '2') or (TH2.Str(E, 'rule_line') = '3')) then
        Inc(Mirror);
    FRec.Add(Ids[26], Mirror = 2, 'items[]');
    var Rd6: Integer:= 0;
    for var E: TJSONValue in Items(Uj, 'resolved_defaults') do
      if SameText(TH2.Str(E, 'from_path'), 'Shade') and SameText(TH2.Str(E, 'to_path'), 'Title') and (TH2.Str(E, 'value') = '3') then
        Inc(Rd6);
    FRec.Add(Ids[27], Rd6 = 1, 'resolved_defaults');
    R:= Run.Eng(['convert-apply', '--unit', Fx.P('fx\LazyForm.pas'), '--rules', Ub, '--db', Run.Db], True);
    FRec.Add(Ids[28], (R.Code = 0) and HasLine(R.Out, UMsg2) and HasLine(R.Out, UMsg3) and not TH2.Match(R.Out, 'PubTo = 4'), R.Out);
    Fx.Put('unr.dfm', UnrDfm);
    R:= Run.Reemit(Fx.P('unr.dfm'), Ub, FromSrc, 'LibLazy.TUnrDst');
    var Ej: TJSONValue:= Run.Js(R.Out);
    var Ej3: Integer:= 0;
    for var E: TJSONValue in Items(Ej, 'unreachable') do
      if (TH2.Str(E, 'line') = '3') and (TH2.Str(E, 'message') = UMsg3) then
        Inc(Ej3);
    FRec.Add(Ids[29], IsOk(Ej) and not TH2.Match(Dfm(Ej), 'PubTo') and TH2.Match(Dfm(Ej), '(?m)^  Title = 7\r?$') and (Ej3 = 1), R.Out);

    // ---- M: #mapping branch order survives an unreachable path
    Fx.Put('k1.dfm', 'object s1: TMapSrc'#10'  Kind = 1'#10'end'#10);
    Fx.Put('k2.dfm', 'object s1: TMapSrc'#10'  Kind = 2'#10'end'#10);
    var Mb: string:= Run.Book('kmap.rules', MHdr + #10'#apply KMap'#10'#mapping KMap'#10'#mapping KMap #when Kind = 1 -> A = 11, PubT = 12'#10 +
      '#mapping KMap #when Kind = 2 -> B = 22'#10'#mapping KMap #else -> C = 99'#10);
    R:= Run.Reemit(Fx.P('k1.dfm'), Mb, 'LibLazy.TMapSrc', 'LibLazy.TMapDst');
    J:= Run.Js(R.Out);
    var D: string:= Dfm(J);
    var M1u: Integer:= 0;
    for var E: TJSONValue in Items(J, 'unreachable') do
      if (TH2.Str(E, 'line') = '4') and SameText(TH2.Str(E, 'path'), 'PubT') and SameText(TH2.Str(E, 'class'), 'LibLazy.TMapDst') then
        Inc(M1u);
    FRec.Add(Ids[30], IsOk(J) and TH2.Match(D, '(?m)^  A = 11\r?$') and not TH2.Match(D, 'PubT') and not TH2.Match(D, 'C = 99') and not TH2.Match(D, 'B = 22') and (M1u = 1), D);  // dl:ok boolean-expression-complexity@2d1d -- REVIEWED 2026-12-09 DTEST4F: the runner's own single Check condition, ported 1:1
    R:= Run.Reemit(Fx.P('k2.dfm'), Mb, 'LibLazy.TMapSrc', 'LibLazy.TMapDst');
    J:= Run.Js(R.Out);
    D:= Dfm(J);
    FRec.Add(Ids[31], (J <> nil) and TH2.Match(D, '(?m)^  B = 22\r?$') and not TH2.Match(D, 'A = 11') and not TH2.Match(D, 'C = 99'), D);
    var Wb: string:= Run.Book('wmap.rules', MHdr + #10'#apply WMap'#10'#mapping WMap'#10'#mapping WMap #when PKind = 1 -> A = 11'#10'#mapping WMap #else -> C = 99'#10);
    R:= Run.Reemit(Fx.P('k1.dfm'), Wb, 'LibLazy.TMapSrc', 'LibLazy.TMapDst');
    J:= Run.Js(R.Out);
    D:= Dfm(J);
    var M3u: Integer:= 0;
    for var E: TJSONValue in Items(J, 'unreachable') do
      if (TH2.Str(E, 'line') = '4') and SameText(TH2.Str(E, 'member'), 'PKind') and SameText(TH2.Str(E, 'visibility'), 'protected') then
        Inc(M3u);
    FRec.Add(Ids[32], IsOk(J) and not TH2.Match(D, 'A = 11') and not TH2.Match(D, 'C = 99') and (M3u = 1), D);
    var Sb: string:= Run.Book('smap.rules', MHdr + #10'#apply SMap'#10'#convert LibLazy.TMapSrc2 -> LibLazy.TMapDst2, LibLazy'#10'#apply SMap'#10 +
      '#mapping SMap'#10'#mapping SMap #when Kind = 1 -> A = 5'#10);
    R:= Run.Eng(['convert-apply', '--unit', Fx.P('fx\MapForm.pas'), '--rules', Sb, '--db', Run.Db, '--format', 'json'], True);
    var Sj: TJSONValue:= Run.Js(R.Out);
    var Su: TArray<TJSONValue>:= Items(Sj, 'unreachable');
    FRec.Add(Ids[33], (R.Code = 0) and IsOk(Sj) and (Length(Su) = 1) and (TH2.Str(Su[0], 'line') = '6') and (TH2.Str(Su[0], 'class') = 'LibLazy.TMapDst2') and  // dl:ok boolean-expression-complexity@8170 -- REVIEWED 2026-12-09 DTEST4F: the runner's own single Check condition, ported 1:1
      (TH2.Str(Su[0], 'message') = UnrMsg(6, 'A', 'A', 'public', 'LibLazy.TMapDst2')), R.Out);
    R:= Run.Eng(['convert-apply', '--unit', Fx.P('fx\MapForm.pas'), '--rules', Sb, '--db', Run.Db], True);
    var B1: TMatch:= TRegEx.Match(R.Out, 'object m1: TMapDst\r?\n(.*?)\bend\b', [roSingleLine, roIgnoreCase]);
    var B2: TMatch:= TRegEx.Match(R.Out, 'object m2: TMapDst2\r?\n(.*?)\bend\b', [roSingleLine, roIgnoreCase]);
    FRec.Add(Ids[34], B1.Success and TH2.Match(B1.Groups[1].Value, 'A = 5') and B2.Success and not TH2.Match(B2.Groups[1].Value, 'A = 5'), R.Out);

    // ---- E + G
    R:= Run.Apply(Run.Book('deep.rules', Hdr + #10'#link Deep <- P1.P2.Leaf2'#10), True);
    J:= Run.Js(R.Out);
    var RdN: Integer:= 0;
    var RdOk: Boolean:= False;
    for var E: TJSONValue in Items(J, 'resolved_defaults') do
      if TH2.Str(E, 'from_path') = 'P1.P2.Leaf2' then
      begin
        Inc(RdN);
        RdOk:= (TH2.Str(E, 'to_path') = 'Deep') and (TH2.Str(E, 'value') = '5');
      end;
    FRec.Add(Ids[35], (R.Code = 0) and IsOk(J), R.Out);
    FRec.Add(Ids[36], (RdN = 1) and RdOk, 'resolved_defaults');
    FRec.Add(Ids[37], (J <> nil) and (J.FindValue('trees_built') = nil), R.Out);
    FRec.Add(Ids[38], (J <> nil) and (TH2.Str(J, 'classes_built') = '4'), 'classes_built=' + TH2.Str(J, 'classes_built'));

    // ---- F + H: convert-reemit
    Fx.Put('part.dfm', PartDfm);
    var Fr: string:= Run.Book('part.rules', Hdr + #10'#link Hue <- Shade'#10'#convert LibLazy.TPartF -> LibLazy.TPartT, LibLazy'#10'#link Hue <- Shade'#10);
    R:= Run.Reemit(Fx.P('part.dfm'), Fr, FromSrc, ToDst);
    D:= Dfm(Run.Js(R.Out));
    var Pm: TMatch:= TRegEx.Match(D, '  object part1: TPartT\r?\n(.*?)  end\r?\n', [roSingleLine, roIgnoreCase]);
    FRec.Add(Ids[39], TH2.Match(D, '(?m)^  Hue = 3\r?$'), R.Out);
    FRec.Add(Ids[40], Pm.Success and not TH2.Match(Pm.Groups[1].Value, 'Hue'), R.Out);
    Fx.Put('h.dfm', HDfm);
    var Hr: string:= Run.Book('h.rules', Hdr + #10'#link Hue <- Shade'#10'#link Deep <- P1.P2.Leaf2'#10'#link Title <- P1.P2.P3.Leaf3'#10 +
      '#convert LibLazy.TPartF -> LibLazy.TPartT, LibLazy'#10'#link Hue <- Shade'#10);
    R:= Run.Reemit(Fx.P('h.dfm'), Hr, FromSrc, ToDst);
    J:= Run.Js(R.Out);
    var Golden: string:= 'object src1: TLazyDst'#13#10'  Hue = 7'#13#10'  Deep = 9'#13#10'  Title = 11'#13#10'  object part1: TPartT'#13#10'    Hue = 4'#13#10'  end'#13#10'end';
    var Got: string:= (if J <> nil then Dfm(J).TrimRight else '<no json>');
    FRec.Add(Ids[41], Got = Golden, 'got: ' + Got.Replace(#13#10, '|'));

    // ---- R: the real BDE book (the runner's -RealBook arm)
    var OldDump: string:= GetEnvironmentVariable('DLT_T4F_OLDDUMPDIR');
    var Want: Boolean:= (GetEnvironmentVariable('DLT_T4F_REALBOOK') = '1') and TH2.LibAvailable;
    if Want then
    begin
      RealBookArm(Run, Fx, FRec, TT4fDb.Guard(TH2.LibPath), OldDump);
      if (OldDump = '') or not TDirectory.Exists(OldDump) then
        FSkip.Add(Ids[OldDumpId]);
    end
    else
      for var I: Integer:= FirstRealId to OldDumpId do
        FSkip.Add(Ids[I]);
  finally
    Run.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs11ConvertLazyPathsTest.TearDownFixture;
begin
  FSkip.Free;
  FRec.Free;
end;

procedure TDLT4fs11ConvertLazyPathsTest.T1LazyPathsCheck(const pId: string);
begin
  if FSkip.Contains(pId) then
    Assert.Pass('SKIP: the real-book arm needs DLT_T4F_REALBOOK=1 and the library DB (R3 also DLT_T4F_OLDDUMPDIR), as the runner needs -RealBook -LibDb [-OldDumpDir]');
  FRec.AssertCheck(pId);
end;

initialization
  var Reg: TArray<string>:= nil;
  for var S: string in Ids do
    Reg:= Reg + [S];
  TC4Registry.Add('T1LazyPathsCheck', Reg);
  TDUnitX.RegisterTestFixture(TDLT4fs11ConvertLazyPathsTest);

end.
