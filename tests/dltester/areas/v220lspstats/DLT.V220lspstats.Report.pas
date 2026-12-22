unit DLT.V220lspstats.Report;

/// <summary>2.2 LSPSTATS (owner decision 2026-12-21): the deterministic DL-versus-DelphiLSP disagreement report --
/// gaps by site kind with counts and examples, conflicts with both answers, a trend per DL version stored in the index
/// DB, and an empty report when nothing disagrees.</summary>
/// <remarks>The project: FooDecl declares TFoo (Bar line 6, Baz line 7, Next) and TQux (Bar line 12); Helper's GetIt
/// returns TObject, so FxUnit's calls through it are unbound in DL. Facts are written straight into the sidecar (no
/// DelphiLSP). Category v220lspstats.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The lsp-stats verb and its site classifier, end to end through the engine.</summary>
  [TestFixture]
  [Category('v220lspstats')]
  TDLV220LspStatsReportTest = class
  strict private
    FFx: TC4Fx;
    procedure PutFact(const pLineText, pName: string; pOccurrence, pDeclLine: Integer; const pOwner, pMember: string);
    procedure PutAllFacts;
    function Run(const pArgs: array of string): string;
    function RunCode(const pArgs: array of string; out pText: string): Integer;
    function Stats(const pExtra: array of string): string;
    procedure PutHelper(const pResultType: string);
    procedure MarkExternal(const pLineText, pName: string; pOccurrence: Integer; const pKind, pTarget: string);
  public
    /// <summary>The project and its index.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Five unbound sites (other, generic, with, inline-var, chain): counts, kind lines
    /// and file:line examples; the DL-bound agreeing site and the intrinsic site (DL stores Inc as a built-in) are agree, not gaps.</summary>
    [Test] procedure T1_GapsGroupedByKind;
    /// <summary>A site DL bound to TFoo.Bar where DelphiLSP names TQux.Bar: listed with both answers.</summary>
    [Test] procedure T2_ConflictListsBothAnswers;
    /// <summary>--json: counts, seven gap kinds each with at most 3 examples, the conflict with dl and lsp targets.</summary>
    [Test] procedure T3_JsonShape;
    /// <summary>Positive control: only agreeing facts -> gaps=0 conflicts=0, "no disagreements", no kind or conflict
    /// section, JSON counts zero.</summary>
    [Test] procedure T4_NoDisagreementsEmptyReport;
    /// <summary>A fact whose site file changed after it was asked is stale: counted, never a gap.</summary>
    [Test] procedure T5_StaleFactIgnored;
    /// <summary>Two runs labelled with two DL versions: --trend lists both, the later with the change; a run with an
    /// existing label replaces its row; DL closing a gap shows as a negative change.</summary>
    [Test] procedure T6_TrendPerVersion;
    /// <summary>No sidecar: exit 2 NOT CHECKED naming the missing file; --trend without a run says no runs recorded.</summary>
    [Test] procedure T7_NoSidecarAndEmptyTrend;
    /// <summary>ClassifyLspSite on source lines: cast, generic, with (same line and block), inline-var, chain,
    /// intrinsic, other.</summary>
    [Test] procedure T8_ClassifySiteKinds;
    /// <summary>DelphiLSP names the IMPLEMENTATION line of the routine DL bound by its declaration line (DelphiLSP's hover goes to the body):
    /// the same routine, so agree, never a conflict. Positive control: the Qux declaration still conflicts.</summary>
    [Test] procedure T9_ImplementationLineIsTheSameRoutine;
    /// <summary>2.3 LSPSTATS2: a site DL bound to a compiler intrinsic or a namespace segment (refs.external_kind
    /// intrinsic / namespace, external_target set, no symbol) agrees with DelphiLSP; a real unbound member stays a gap.</summary>
    [Test] procedure T10_IntrinsicAndNamespaceTargetsAgree;
    /// <summary>A value-kind external_target names a library member, not a compiler built-in: without --library-db it is
    /// still a gap (positive control for T10).</summary>
    [Test] procedure T11_ValueKindExternalTargetStaysGap;
    /// <summary>--library-db: a routine site bound to a library name (external_target, no external_kind) agrees when the
    /// library declares that name where DelphiLSP says; a name the library lacks stays a gap; without the flag it is a gap.</summary>
    [Test] procedure T12_LibraryDbAnswersExternalTarget;
    /// <summary>Two --library-db: the first lacks the name, the second declares it; the site agrees. The first alone leaves it a gap.</summary>
    [Test] procedure T13_SecondLibraryDbIsConsulted;
    /// <summary>--trend lists runs in recorded order, not by label text: 2.2.0, 2.2.0+lib, 2.2.0+A, 2.2.0+B; 2.10.0 then 2.9.0 stays as recorded.</summary>
    [Test] procedure T14_TrendInRecordedOrder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DRagLint.Index.LspStats;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  FACTS = '_D-RAG\Fx.typefacts.sqlite';
  BAR_LINE = 6;
  BAZ_LINE = 7;
  BAR_IMPL_LINE = 19;
  GAPS_ALL = 5;
  QUX_BAR_LINE = 12;
  SRC_DECL = 'unit FooDecl;' + LF + 'interface' + LF + 'type' + LF + '  TFoo = class' + LF + '  public' + LF + '    procedure Bar;' + LF +
    '    procedure Baz;' + LF + '    function Next: TObject;' + LF + '  end;' + LF + '  TQux = class' + LF + '  public' + LF + '    procedure Bar;' + LF +
    '  end;' + LF + '  TGen = class' + LF + '  public' + LF + '    class function Make<T>: TFoo;' + LF + '  end;' + LF + 'implementation' + LF +
    'procedure TFoo.Bar;' + LF + 'begin' + LF + 'end;' + LF + 'procedure TFoo.Baz;' + LF + 'begin' + LF + 'end;' + LF +
    'function TFoo.Next: TObject;' + LF + 'begin' + LF + '  Result:= nil;' + LF + 'end;' + LF + 'procedure TQux.Bar;' + LF + 'begin' + LF + 'end;' + LF +
    'class function TGen.Make<T>: TFoo;' + LF + 'begin' + LF + '  Result:= nil;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_LINES: array[0..22] of string = ('unit FxUnit;', 'interface', 'procedure Run;', 'implementation', 'uses', '  FooDecl, Helper;',
    'procedure Run;', 'var', '  F: TFoo;', '  N: Integer;', 'begin', '  F:= TFoo.Create;', '  F.Bar;', '  GetIt.Bar;',
    '  TGen.Make<TFoo>.Baz;', '  with GetIt do Bar;', '  var V := GetIt;', '  V.Bar;', '  F.Next.Bar;', '  Inc(N);', '  F.Bar;', 'end;', 'end.');
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FooDecl in ''FooDecl.pas'',' + LF + '  Helper in ''Helper.pas'',' + LF +
    '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + '  Run;' + LF + 'end.' + LF;

procedure TDLV220LspStatsReportTest.PutHelper(const pResultType: string);
begin
  FFx.Put('Helper.pas', 'unit Helper;' + LF + 'interface' + LF + 'uses' + LF + '  FooDecl;' + LF + 'function GetIt: ' + pResultType + ';' + LF +
    'implementation' + LF + 'function GetIt: ' + pResultType + ';' + LF + 'begin' + LF + '  Result:= nil;' + LF + 'end;' + LF + 'end.' + LF);
end;

procedure TDLV220LspStatsReportTest.Setup;
begin
  FFx:= TC4Fx.Create('v220-lspstats');
  FFx.Put('FooDecl.pas', SRC_DECL);
  PutHelper('TObject');
  var Src: string:= string.Join(LF, SRC_LINES) + LF;
  FFx.Put('FxUnit.pas', Src);
  FFx.Put('Fx.dpr', SRC_DPR);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index; ' + R.Out);
end;

procedure TDLV220LspStatsReportTest.TearDown;
begin
  FreeAndNil(FFx);
end;

{ The fact DelphiLSP would give for the pOccurrence-th line whose text is pLineText: the name at its last occurrence
  in the line, declared at FooDecl.pas line pDeclLine. }
procedure TDLV220LspStatsReportTest.PutFact(const pLineText, pName: string; pOccurrence, pDeclLine: Integer; const pOwner, pMember: string);
begin
  var LineNo: Integer:= 0;
  var Seen: Integer:= 0;
  for var I: Integer:= 0 to High(SRC_LINES) do
    if SRC_LINES[I] = pLineText then
    begin
      Inc(Seen);
      if Seen = pOccurrence then LineNo:= I + 1;
    end;
  Assert.IsTrue(LineNo > 0, 'fixture line exists: ' + pLineText);
  var F: TTypeFact:= Default(TTypeFact);
  F.FilePath:= FFx.P('FxUnit.pas');
  F.FileHash:= FileContentHash(F.FilePath);
  F.Line:= LineNo;
  F.Col:= SRC_LINES[LineNo - 1].LastIndexOf(pName) + 1;
  F.Name:= pName;
  F.Signature:= 'procedure ' + pOwner + '.' + pMember;
  F.DeclKind:= 'procedure';
  F.OwnerQName:= pOwner;
  F.MemberName:= pMember;
  F.DeclPath:= FFx.P('FooDecl.pas');
  F.DeclLine:= pDeclLine;
  F.DeclHash:= FileContentHash(F.DeclPath);
  F.Outcome:= tfoAnswered;
  var S: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    S.Put(F);
  finally
    S.Free;
  end;
end;

{ 1 agree, 6 gaps (one per kind but cast), 1 conflict. }
procedure TDLV220LspStatsReportTest.PutAllFacts;
begin
  PutFact('  F.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  PutFact('  GetIt.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  PutFact('  TGen.Make<TFoo>.Baz;', 'Baz', 1, BAZ_LINE, 'TFoo', 'Baz');
  PutFact('  with GetIt do Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  PutFact('  V.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  PutFact('  F.Next.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  PutFact('  Inc(N);', 'Inc', 1, 1, 'System', 'Inc');
  PutFact('  F.Bar;', 'Bar', 2, QUX_BAR_LINE, 'TQux', 'Bar');
end;

function TDLV220LspStatsReportTest.RunCode(const pArgs: array of string; out pText: string): Integer;
begin
  FFx.OutOnly:= True;
  try
    var R: TC4Res:= FFx.Run(pArgs);
    pText:= R.Out;
    Result:= R.Code;
  finally
    FFx.OutOnly:= False;
  end;
end;

function TDLV220LspStatsReportTest.Run(const pArgs: array of string): string;
begin
  var Code: Integer:= RunCode(pArgs, Result);
  Assert.AreEqual(0, Code, 'exit; ' + Result);
end;

function TDLV220LspStatsReportTest.Stats(const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['lsp-stats', '--db', FFx.P(DB)];
  for var X: string in pExtra do A:= A + [X];
  Result:= Run(A);
end;

procedure TDLV220LspStatsReportTest.T1_GapsGroupedByKind;
begin
  PutAllFacts;
  var T: string:= Stats([]);
  Assert.Contains(T, 'facts=8 used=8 stale=0 no-site=0 agree=2 gaps=5 conflicts=1', 'counts line: ' + T);
  for var K: string in ['generic     1', 'with        1', 'inline-var  1', 'chain       1', 'other       1'] do
    Assert.Contains(T, K, 'kind line ' + K + ': ' + T);
  Assert.DoesNotContain(T, 'cast', 'a kind without a gap prints no line: ' + T);
  Assert.Contains(T, 'FxUnit.pas:14:', 'example of the plain site: ' + T);
  Assert.Contains(T, 'FxUnit.pas:15:', 'example of the generic site: ' + T);
  Assert.DoesNotContain(T, 'FxUnit.pas:20:', 'the intrinsic site DL stored as a built-in agrees (2.3), it is no gap: ' + T);
  Assert.DoesNotContain(T, 'FxUnit.pas:13:', 'the agreeing site is no gap: ' + T);
end;

procedure TDLV220LspStatsReportTest.T2_ConflictListsBothAnswers;
begin
  PutAllFacts;
  var T: string:= Stats([]);
  var Pos: Integer:= T.IndexOf('conflicts (');
  Assert.IsTrue(Pos >= 0, 'conflict section: ' + T);
  var C: string:= T.Substring(Pos);
  Assert.Contains(C, 'FxUnit.pas:21:', 'the conflicting site: ' + C);
  Assert.Contains(C, 'DL : FooDecl.TFoo.Bar', 'DL answer: ' + C);
  Assert.Contains(C, 'FooDecl.pas:6)', 'DL declaration line: ' + C);
  Assert.Contains(C, 'LSP: TQux.Bar', 'LSP answer: ' + C);
  Assert.Contains(C, 'FooDecl.pas:12)', 'LSP declaration line: ' + C);
end;

procedure TDLV220LspStatsReportTest.T3_JsonShape;
begin
  PutAllFacts;
  var J: string:= Stats(['--json', '--examples', '1']);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(J);
  try
    Assert.IsTrue(V is TJSONObject, 'a JSON object: ' + J);
    var O: TJSONObject:= TJSONObject(V);
    Assert.AreEqual(5, O.GetValue<Integer>('gaps'), 'gaps');
    Assert.AreEqual(1, O.GetValue<Integer>('conflicts'), 'conflicts');
    Assert.AreEqual(2, O.GetValue<Integer>('agree'), 'agree');
    var Kinds: TJSONArray:= O.GetValue<TJSONArray>('gap_kinds');
    Assert.AreEqual(7, Kinds.Count, 'seven kinds');
    var WithKind: TJSONObject:= nil;
    for var E: TJSONValue in Kinds do
      if TJSONObject(E).GetValue<string>('kind') = 'with' then WithKind := TJSONObject(E);
    Assert.IsNotNull(WithKind, 'kind with');
    Assert.AreEqual(1, WithKind.GetValue<Integer>('count'), 'with count');
    var Ex: TJSONObject:= TJSONObject(WithKind.GetValue<TJSONArray>('examples')[0]);
    Assert.AreEqual(16, Ex.GetValue<Integer>('line'), 'example line');
    Assert.EndsWith('FxUnit.pas', Ex.GetValue<string>('file'), 'example file');
    var Cf: TJSONObject:= TJSONObject(O.GetValue<TJSONArray>('conflict_list')[0]);
    Assert.AreEqual(21, Cf.GetValue<Integer>('line'), 'conflict line');
    Assert.AreEqual(QUX_BAR_LINE, Cf.GetValue<TJSONObject>('lsp').GetValue<Integer>('line'), 'lsp declaration line');
    Assert.AreEqual(1, Cf.GetValue<TJSONArray>('dl').Count, 'dl targets');
  finally
    V.Free;
  end;
end;

procedure TDLV220LspStatsReportTest.T4_NoDisagreementsEmptyReport;
begin
  PutFact('  F.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  var T: string:= Stats([]);
  Assert.Contains(T, 'agree=1 gaps=0 conflicts=0 -- no disagreements', 'counts line: ' + T);
  Assert.DoesNotContain(T, 'gaps by kind', 'no gap section: ' + T);
  Assert.DoesNotContain(T, 'conflicts (', 'no conflict section: ' + T);
  var J: string:= Stats(['--json']);
  Assert.Contains(J, '"gaps":0', 'json gaps: ' + J);
  Assert.Contains(J, '"conflicts":0', 'json conflicts: ' + J);
  Assert.DoesNotContain(J, '"file"', 'no example rows: ' + J);
end;

procedure TDLV220LspStatsReportTest.T5_StaleFactIgnored;
begin
  PutFact('  GetIt.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  TFile.AppendAllText(FFx.P('FxUnit.pas'), '{ edited }' + LF);
  var T: string:= Stats([]);
  Assert.Contains(T, 'facts=1 used=0 stale=1', 'the stale fact is counted: ' + T);
  Assert.Contains(T, 'gaps=0 conflicts=0 -- no disagreements', 'and is no gap: ' + T);
end;

procedure TDLV220LspStatsReportTest.T6_TrendPerVersion;
begin
  PutAllFacts;
  Stats(['--dl-version', '2.1.0']);
  PutHelper('TFoo');
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'reindex; ' + R.Out);
  var Second: string:= Stats(['--dl-version', '2.2.0', '--json']);
  var Trend: string:= Run(['lsp-stats', '--db', FFx.P(DB), '--trend', '--json']);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Trend);
  try
    var Runs: TJSONArray:= TJSONObject(V).GetValue<TJSONArray>('runs');
    Assert.AreEqual(2, Runs.Count, 'two runs: ' + Trend);
    var First: TJSONObject:= TJSONObject(Runs[0]);
    var Last: TJSONObject:= TJSONObject(Runs[1]);
    Assert.AreEqual('2.1.0', First.GetValue<string>('dl_version'));
    Assert.AreEqual(GAPS_ALL, First.GetValue<Integer>('gaps'), 'first run gaps');
    Assert.AreEqual('2.2.0', Last.GetValue<string>('dl_version'));
    Assert.IsTrue(Last.GetValue<Integer>('gaps') < GAPS_ALL, 'DL closed gaps once GetIt returns TFoo: ' + Second);
    Assert.AreEqual(Last.GetValue<Integer>('gaps') - GAPS_ALL, Last.GetValue<Integer>('delta_gaps'), 'delta_gaps');
  finally
    V.Free;
  end;
  Stats(['--dl-version', '2.1.0']);
  Trend:= Run(['lsp-stats', '--db', FFx.P(DB), '--trend', '--json']);
  Assert.Contains(Trend, '"dl_version":"2.1.0"', 'a rerun with a label keeps one row: ' + Trend);
  var Text: string:= Run(['lsp-stats', '--db', FFx.P(DB), '--trend']);
  Assert.Contains(Text, '2.1.0', 'text trend lists 2.1.0: ' + Text);
  Assert.Contains(Text, '2.2.0', 'text trend lists 2.2.0: ' + Text);
  Stats(['--dl-version', '9.9.9', '--no-record']);
  Assert.DoesNotContain(Run(['lsp-stats', '--db', FFx.P(DB), '--trend']), '9.9.9', '--no-record stores nothing');
end;

procedure TDLV220LspStatsReportTest.T7_NoSidecarAndEmptyTrend;
begin
  var T: string;
  var Code: Integer:= RunCode(['lsp-stats', '--db', FFx.P(DB)], T);
  Assert.AreEqual(2, Code, 'NOT CHECKED without a sidecar; ' + T);
  FFx.OutOnly:= False;
  var R: TC4Res:= FFx.Run(['lsp-stats', '--db', FFx.P(DB)]);
  Assert.Contains(R.Out, 'no typefacts sidecar', 'names the reason: ' + R.Out);
  Assert.Contains(Run(['lsp-stats', '--db', FFx.P(DB), '--trend']), 'no runs recorded', 'empty trend');
end;

procedure TDLV220LspStatsReportTest.T8_ClassifySiteKinds;
begin
  var L: TArray<string>:= [
    '  TFoo(GetIt).Baz;',                { 1 cast }
    '  (GetIt as TFoo).Baz;',            { 2 cast }
    '  TGen.Make<TFoo>.Baz;',            { 3 generic: receiver ends with > }
    '  List.Add<Integer>(1);',           { 4 generic: the name carries type arguments }
    '  with GetIt do',                   { 5 }
    '  begin',                           { 6 }
    '    Bar;',                          { 7 with: block }
    '  with GetIt do Bar;',              { 8 with: same line }
    '  var V := GetIt;',                 { 9 }
    '  V.Bar;',                          { 10 inline-var }
    '  F.Next.Bar;',                     { 11 chain }
    '  GetIt(1).Bar;',                   { 12 chain }
    '  Inc(N);',                         { 13 intrinsic }
    '  GetIt.Bar;'];                     { 14 other }
  Assert.AreEqual(Ord(lskCast), Ord(ClassifyLspSite(L, 1, 15, 'Baz')), 'T(x).');
  Assert.AreEqual(Ord(lskCast), Ord(ClassifyLspSite(L, 2, 19, 'Baz')), '(x as T).');
  Assert.AreEqual(Ord(lskGeneric), Ord(ClassifyLspSite(L, 3, 19, 'Baz')), '>.');
  Assert.AreEqual(Ord(lskGeneric), Ord(ClassifyLspSite(L, 4, 8, 'Add')), 'name<T>');
  Assert.AreEqual(Ord(lskWith), Ord(ClassifyLspSite(L, 7, 5, 'Bar')), 'with block');
  Assert.AreEqual(Ord(lskWith), Ord(ClassifyLspSite(L, 8, 17, 'Bar')), 'with same line');
  Assert.AreEqual(Ord(lskInlineVar), Ord(ClassifyLspSite(L, 10, 5, 'Bar')), 'inline var');
  Assert.AreEqual(Ord(lskChain), Ord(ClassifyLspSite(L, 11, 10, 'Bar')), 'dotted path');
  Assert.AreEqual(Ord(lskChain), Ord(ClassifyLspSite(L, 12, 12, 'Bar')), 'call result');
  Assert.AreEqual(Ord(lskIntrinsic), Ord(ClassifyLspSite(L, 13, 3, 'Inc')), 'intrinsic');
  Assert.AreEqual(Ord(lskOther), Ord(ClassifyLspSite(L, 14, 9, 'Bar')), 'other');
  Assert.AreEqual(Ord(lskOther), Ord(ClassifyLspSite(L, 99, 1, 'X')), 'line out of range');
end;

procedure TDLV220LspStatsReportTest.T9_ImplementationLineIsTheSameRoutine;
begin
  PutFact('  F.Bar;', 'Bar', 1, BAR_IMPL_LINE, 'TFoo', 'Bar');
  PutFact('  F.Bar;', 'Bar', 2, QUX_BAR_LINE, 'TQux', 'Bar');
  var T: string:= Stats([]);
  Assert.Contains(T, 'agree=1 gaps=0 conflicts=1', 'impl line agrees, the other declaration conflicts: ' + T);
end;

{ Writes what the resolver stores for a library-bound site onto the ref at the pOccurrence-th line whose text is pLineText.
  pKind '' stores NULL (a routine target). }
procedure TDLV220LspStatsReportTest.MarkExternal(const pLineText, pName: string; pOccurrence: Integer; const pKind, pTarget: string);
begin
  var LineNo: Integer:= 0;
  var Seen: Integer:= 0;
  for var I: Integer:= 0 to High(SRC_LINES) do
    if SRC_LINES[I] = pLineText then
    begin
      Inc(Seen);
      if Seen = pOccurrence then LineNo:= I + 1;
    end;
  Assert.IsTrue(LineNo > 0, 'fixture line exists: ' + pLineText);
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  try
    Conn.Params.Values['DriverID']:= 'SQLite';
    Conn.Params.Values['Database']:= FFx.P(DB);
    Conn.Params.Values['LockingMode']:= 'Normal';
    Conn.Connected:= True;
    var N: Integer:= Conn.ExecSQL('UPDATE refs SET symbol_id = NULL, external_kind = NULLIF(:k, ''''), external_target = :t WHERE start_line = :l AND start_col = :c ' +
      'AND kind IN (''call'', ''member-access'') AND file_id = (SELECT id FROM files WHERE path LIKE ''%FxUnit.pas'')',
      [pKind, pTarget, LineNo, SRC_LINES[LineNo - 1].LastIndexOf(pName) + 1]);
    Assert.IsTrue(N >= 1, 'refs marked at ' + pLineText);
  finally
    Conn.Free;
  end;
end;

procedure TDLV220LspStatsReportTest.T10_IntrinsicAndNamespaceTargetsAgree;
begin
  PutFact('  Inc(N);', 'Inc', 1, 1, 'System', 'Inc');
  PutFact('  F.Next.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  PutFact('  GetIt.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  MarkExternal('  Inc(N);', 'Inc', 1, 'intrinsic', 'System.@intrinsic.Inc');
  MarkExternal('  F.Next.Bar;', 'Bar', 1, 'namespace', 'FooDecl');
  var T: string:= Stats(['--no-record']);
  Assert.Contains(T, 'agree=2 gaps=1 conflicts=0', 'intrinsic + namespace agree, the real unbound member is the only gap: ' + T);
  Assert.Contains(T, 'FxUnit.pas:14:', 'the unbound GetIt.Bar is the gap: ' + T);
  Assert.DoesNotContain(T, 'intrinsic   1', 'the intrinsic site is no gap: ' + T);
end;

procedure TDLV220LspStatsReportTest.T11_ValueKindExternalTargetStaysGap;
begin
  PutFact('  GetIt.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  MarkExternal('  GetIt.Bar;', 'Bar', 1, 'value', 'Lib.Thing.Bar');
  var T: string:= Stats(['--no-record']);
  Assert.Contains(T, 'agree=0 gaps=1 conflicts=0', 'value-kind target is no built-in: ' + T);
end;

procedure TDLV220LspStatsReportTest.T12_LibraryDbAnswersExternalTarget;
begin
  PutFact('  GetIt.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  PutFact('  V.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  MarkExternal('  GetIt.Bar;', 'Bar', 1, '', 'FooDecl.TFoo.Bar');
  MarkExternal('  V.Bar;', 'Bar', 1, '', 'Nope.TMissing.Bar');
  Assert.Contains(Stats(['--no-record']), 'agree=0 gaps=2', 'without a library both are gaps');
  var Lib: string:= FFx.P('_D-RAG\Lib.sqlite');
  TFile.Copy(FFx.P(DB), Lib, True);
  var T: string:= Stats(['--no-record', '--library-db', Lib]);
  Assert.Contains(T, 'agree=1 gaps=1 conflicts=0', 'the library declares FooDecl.TFoo.Bar at the line DelphiLSP names; Nope.TMissing.Bar is unknown: ' + T);
  Assert.DoesNotContain(T, 'FxUnit.pas:14:', 'the library-bound site is no gap: ' + T);
  Assert.Contains(T, 'FxUnit.pas:18:', 'the unknown name stays a gap: ' + T);
end;

procedure TDLV220LspStatsReportTest.T13_SecondLibraryDbIsConsulted;
begin
  PutFact('  GetIt.Bar;', 'Bar', 1, BAR_LINE, 'TFoo', 'Bar');
  MarkExternal('  GetIt.Bar;', 'Bar', 1, '', 'FooDecl.TFoo.Bar');
  var LibA: string:= FFx.P('_D-RAG\LibA.sqlite');
  var LibB: string:= FFx.P('_D-RAG\LibB.sqlite');
  TFile.Copy(FFx.P(DB), LibA, True);
  TFile.Copy(FFx.P(DB), LibB, True);
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  try
    Conn.Params.Values['DriverID']:= 'SQLite';
    Conn.Params.Values['Database']:= LibA;
    Conn.Params.Values['LockingMode']:= 'Normal';
    Conn.Connected:= True;
    Conn.ExecSQL('UPDATE symbols SET qualified_name = ''Other.Renamed'' WHERE qualified_name = ''FooDecl.TFoo.Bar'' COLLATE NOCASE');
  finally
    Conn.Free;
  end;
  Assert.Contains(Stats(['--no-record', '--library-db', LibA]), 'agree=0 gaps=1', 'the first library lacks the name: a gap');
  var T: string:= Stats(['--no-record', '--library-db', LibA, '--library-db', LibB]);
  Assert.Contains(T, 'agree=1 gaps=0 conflicts=0', 'the second library declares it: ' + T);
end;

procedure TDLV220LspStatsReportTest.T14_TrendInRecordedOrder;
begin
  PutAllFacts;
  for var L: string in ['2.2.0', '2.2.0+lib', '2.2.0+A', '2.2.0+B'] do Stats(['--dl-version', L]);
  var T: string:= Run(['lsp-stats', '--db', FFx.P(DB), '--trend']);
  var P0: Integer:= T.IndexOf('2.2.0+lib');
  var P1: Integer:= T.IndexOf('2.2.0+A');
  var P2: Integer:= T.IndexOf('2.2.0+B');
  Assert.IsTrue((P0 >= 0) and (P0 < P1) and (P1 < P2), 'recorded order +lib, +A, +B: ' + T);
  Assert.IsTrue(T.IndexOf('2.2.0') < P0, 'plain 2.2.0 first: ' + T);
  Stats(['--dl-version', '2.10.0']);
  Stats(['--dl-version', '2.9.0']);
  T:= Run(['lsp-stats', '--db', FFx.P(DB), '--trend']);
  Assert.IsTrue(T.IndexOf('2.10.0') < T.IndexOf('2.9.0'), 'recorded order, not numeric order: ' + T);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220LspStatsReportTest);

end.
