unit DLT.Ported.AmbiguousLongReceiver;

/// <summary>Rule ambiguous-unit-reference must not report a member call whose receiver is
/// a fluent chain past the old 512-char cap; a bare call with the same two units used
/// still reports (positive control).</summary>
/// <remarks>Twin of tests\autotest\run_ambiguous_unit_long_receiver.ps1 (3 checks -> 3 tests,
/// same expectations). Route W: index, sql and lint-all run in-process on emitted
/// fixtures. Category ported.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_ambiguous_unit_long_receiver.ps1 twin.</summary>
  [TestFixture]
  [Category('ported')]
  TDLAmbiguousLongReceiverTest = class
  strict private
    FWork: string;
    FPre : string;
    FHits: TArray<string>;
  public
    /// <summary>Emits the five units, indexes them, runs the sql precondition and lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>precondition: chained Twin has call + member-access rows, both with the &gt;512-char receiver recorded.</summary>
    [Test] procedure PreconditionLongReceiverRecorded;
    /// <summary>NEG: .Twin after a receiver the index lost -&gt; nothing.</summary>
    [Test] procedure ChainedTwinNotReported;
    /// <summary>bare Twin with uA and uB used -&gt; one finding (1 in all).</summary>
    [Test] procedure BareTwinReportedOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

const
  CHAIN_LINKS = 12;
  RULE_TAG = 'ambiguous-unit-reference:';
  PRE_SQL = 'select count(*) n from refs r join files f on f.id=r.file_id where f.path like ''%uChain.pas'' ' +
    'and r.name_text=''Twin'' and length(coalesce(r.receiver_text,'''')) > 512 and r.kind in (''call'',''member-access'')';

procedure TDLAmbiguousLongReceiverTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('ambig-longrcv');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'System.pas'), 'unit System;'#10'interface'#10'implementation'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uA.pas'), 'unit uA;'#10'interface'#10'procedure Twin(const A: string);'#10 +
    'implementation'#10'procedure Twin(const A: string); begin end;'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uB.pas'), 'unit uB;'#10'interface'#10'procedure Twin(const A: string);'#10 +
    'implementation'#10'procedure Twin(const A: string); begin end;'#10'end.'#10);
  { 12 links of 48+ chars each: the receiver of the 13th link is well past 512 chars. }
  var Chain: string:= DupeString('    .Replace(''@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@'', ''abcdefghijkl'')'#10, CHAIN_LINKS);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uChain.pas'), 'unit uChain;'#10'interface'#10'implementation'#10'uses uA, uB;'#10 +
    'procedure P;'#10'var S: string;'#10'begin'#10'  S'#10 + Chain + '    .Twin(''x'');'#10'end;'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uBare.pas'), 'unit uBare;'#10'interface'#10'implementation'#10'uses uA, uB;'#10 +
    'procedure P;'#10'begin'#10'  Twin(''y'');'#10'end;'#10'end.'#10);
  var Db: string:= TPath.Combine(FWork, 'ar.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db], FWork);
  FPre:= TDLEngine.Run(['sql', '--query', PRE_SQL, '--db', Db, '--json'], FWork).StdOut;
  FHits:= nil;
  var Lint: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Db, '--rule', 'ambiguous-unit-reference'], FWork);
  for var L: string in Lint.Both.Replace(#13#10, #10).Split([#10]) do
    if L.Contains(RULE_TAG) then FHits:= FHits + [L];
end;

procedure TDLAmbiguousLongReceiverTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLAmbiguousLongReceiverTest.PreconditionLongReceiverRecorded;
begin
  var Q: TDLSqlResult:= TDLJson.Sql(FPre);
  Assert.IsTrue(Q.Parsed, 'sql --json parsed: ' + FPre);
  Assert.AreEqual(1, Q.RowCount, 'one count row');
  Assert.AreEqual('2', Q.Cell(0, 'n'), 'call + member-access rows with the long receiver');
end;

procedure TDLAmbiguousLongReceiverTest.ChainedTwinNotReported;
begin
  for var H: string in FHits do
    Assert.DoesNotContain(H, 'uChain.pas', 'finding on the chained call: ' + string.Join(' | ', FHits));
  Assert.Pass('no finding on uChain.pas');
end;

procedure TDLAmbiguousLongReceiverTest.BareTwinReportedOnce;
begin
  Assert.AreEqual(1, Integer(Length(FHits)), 'findings in all: ' + string.Join(' | ', FHits));
  Assert.Contains(FHits[0], 'uBare.pas:7:3', 'site');
  Assert.Contains(FHits[0], 'Twin is declared by ua and by ub', 'message');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLAmbiguousLongReceiverTest);

end.
