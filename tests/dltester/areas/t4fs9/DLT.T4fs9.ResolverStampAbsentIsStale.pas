unit DLT.T4fs9.ResolverStampAbsentIsStale;

/// <summary>Twin of run_resolver_stamp_absent_is_stale.ps1 (1.68 DTEST4F slice 9): an ABSENT resolver stamp (schema_meta key resolver_fingerprint) is STALE, and `index --all` honours `--resolve-only`. Case C (matching stamp, unchanged corpus) must still SKIP the calls pass; case B (aged stamp) and case A (stamp removed) must announce the change and run a WHOLE-DB calls pass, and A must restore the stamp; case D (`index --all --only Proj --resolve-only` on the manifest fixture) must skip the walk and still run the whole-DB calls pass.</summary>
/// <remarks>Twin of run_resolver_stamp_absent_is_stale.ps1, check for check (18 labels, loop-free). The runner writes schema_meta through DlSqlite.ps1; the twin uses FireDAC on the SCRATCH fixture DB it just indexed (the engine's `sql` verb is read-only). Case D copies tests\fixtures\manifest into the scratch folder, so the config's relative outDir writes there, never into the repo. Every engine call is a spawned process (stdout + stderr merged, the runner's 2&gt;&amp;1). No real DB is opened. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolver_stamp_absent_is_stale.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9ResolverStampAbsentIsStaleTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T9StampCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdIdx = 'the fixture indexed';
  IdStamp0 = 'a fresh index carries a resolver stamp';
  IdCSkip = 'the calls pass is skipped';
  IdCNoClaim = 'and it does NOT claim the resolver changed';
  IdBAged = 'the stamp was actually aged on disk';
  IdBAnn = 'it announces the resolver change';
  IdBRuns = 'and the calls pass RUNS (B)';
  IdBWhole = 'as a WHOLE-DB pass (B)';
  IdAGone = 'the stamp was actually removed on disk';
  IdAUnch = 'and this is a genuinely UNCHANGED corpus, so nothing else can force the pass';
  IdANoStamp = 'it says the DB carries no resolver stamp';
  IdARuns = 'the calls pass RUNS (A)';
  IdAWhole = 'as a WHOLE-DB pass (A)';
  IdARestored = 'and the stamp is restored, so it now tells the truth';
  IdDFix = 'manifest fixture present';
  IdDWalk = 'it announces the walk-skip';
  IdDRuns = 'and the calls pass RUNS anyway';
  IdDWhole = 'as a WHOLE-DB pass (D)';
  AbsentText = '(absent)';
  SkippedRx = 'stage:\s+calls\s+--\s+skipped';
  UnitCallee = 'unit uCallee;'#10'interface'#10'procedure Target;'#10'implementation'#10'procedure Target;'#10'begin'#10'end;'#10'end.'#10;
  UnitCaller = 'unit uCaller;'#10'interface'#10'uses uCallee;'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'begin'#10'  Target;'#10'end;'#10'end.'#10;

procedure Exec(const pDb, pSql: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= TT4fDb.Guard(pDb);
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(pSql);
  finally
    C.Free;
  end;
end;

{ The runner's Read-Stamp: the stored value, or '(absent)'. }
function ReadStamp(const pDb: string): string;
begin
  Result:= AbsentText;
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= TT4fDb.Guard(pDb);
    C.LoginPrompt:= False;
    C.Open;
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open('SELECT value FROM schema_meta WHERE key=''resolver_fingerprint''');
      if not Q.Eof then
        Result:= Q.Fields[0].AsString;
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

function Engine(const pArgs: array of string; const pWork: string): string;
begin
  Result:= TDLProcess.Run(TT3.Exe, pArgs, pWork).Both;
end;

{ Write time + length of the two fixture sources: equal before and after means no file was written. }
function SrcState(pFx: TC4Fx): string;
begin
  Result:= '';
  for var F: string in ['src\uCallee.pas', 'src\uCaller.pas'] do
    Result:= Result + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTime(pFx.P(F))) + '/' + IntToStr(Length(pFx.Bytes(F))) + ';';
end;

procedure TDLT4fs9ResolverStampAbsentIsStaleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-stamp');
  try
    var Work: string:= Fx.Work;
    var Src: string:= Fx.P('src');
    Fx.Put('src\uCallee.pas', UnitCallee);
    Fx.Put('src\uCaller.pas', UnitCaller);
    var Db: string:= TT4fDb.Guard(Fx.P('stamp.sqlite'));

    Engine(['index', Src, '--db', Db], Work);
    FRec.Add(IdIdx, TFile.Exists(Db), Db);
    var Stamp0: string:= ReadStamp(Db);
    FRec.Add(IdStamp0, C4Rx(Stamp0, '^r='), Stamp0);

    // CASE C -- a MATCHING stamp with no file change must still SKIP
    var Matching: string:= Engine(['index', Src, '--db', Db], Work);
    FRec.Add(IdCSkip, C4Rx(Matching, SkippedRx), 'RED here means every unchanged index now pays a whole-DB resolve: ' + Matching);
    FRec.Add(IdCNoClaim, not C4Rx(Matching, 'Resolver changed|no resolver stamp'), Matching);

    // CASE B -- a MISMATCHED stamp is stale
    Exec(Db, 'UPDATE schema_meta SET value=''r=0.0.1-ancient;schema=21'' WHERE key=''resolver_fingerprint''');
    var Aged: string:= ReadStamp(Db);
    FRec.Add(IdBAged, C4Rx(Aged, 'ancient'), Aged);
    var Mismatch: string:= Engine(['index', Src, '--db', Db], Work);
    FRec.Add(IdBAnn, C4Rx(Mismatch, 'Resolver changed since this DB was resolved'), Mismatch);
    FRec.Add(IdBRuns, not C4Rx(Mismatch, SkippedRx), Mismatch);
    FRec.Add(IdBWhole, C4Rx(Mismatch, 'WHOLE-DB pass'), 'a scoped pass would leave the rest of the database on the old resolver: ' + Mismatch);

    // CASE A -- an ABSENT stamp is stale (the 2026-08-31 defect)
    var Before: string:= SrcState(Fx);
    Exec(Db, 'DELETE FROM schema_meta WHERE key=''resolver_fingerprint''');
    var Gone: string:= ReadStamp(Db);
    FRec.Add(IdAGone, Gone = AbsentText, Gone);
    var Absent: string:= Engine(['index', Src, '--db', Db], Work);
    FRec.Add(IdAUnch, Before = SrcState(Fx), 'a source file changed between the runs');
    FRec.Add(IdANoStamp, C4Rx(Absent, 'no resolver stamp'), 'RED means the grandfather clause is back: ' + Absent);
    FRec.Add(IdARuns, not C4Rx(Absent, SkippedRx), 'RED is the exact incident: ' + Absent);
    FRec.Add(IdAWhole, C4Rx(Absent, 'WHOLE-DB pass'), Absent);
    var Stamp1: string:= ReadStamp(Db);
    FRec.Add(IdARestored, Stamp1 = Stamp0, 'before=' + Stamp0 + ' after=' + Stamp1);

    // CASE D -- index --all must honour --resolve-only (the fixture is COPIED so the config's outDir stays in scratch)
    Fx.CopyFixture('tests\fixtures\manifest', 'manifest');
    var Cfg: string:= Fx.P('manifest\global.drag-lint.json');
    FRec.Add(IdDFix, TFile.Exists(Cfg), Cfg);
    if TFile.Exists(Cfg) then
    begin
      Engine(['index', '--all', '--only', 'Proj', '--config', Cfg], Work);
      var AllRo: string:= Engine(['index', '--all', '--only', 'Proj', '--resolve-only', '--config', Cfg], Work);
      FRec.Add(IdDWalk, C4Rx(AllRo, 'skipping the walk'), 'RED means --all accepted --resolve-only and dropped it: ' + AllRo);
      FRec.Add(IdDRuns, not C4Rx(AllRo, SkippedRx), 'with the walk skipped ParsedFiles is 0: ' + AllRo);
      FRec.Add(IdDWhole, C4Rx(AllRo, 'WHOLE-DB pass'), AllRo);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9ResolverStampAbsentIsStaleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9ResolverStampAbsentIsStaleTest.T9StampCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T9StampCheck', [IdIdx, IdStamp0, IdCSkip, IdCNoClaim, IdBAged, IdBAnn, IdBRuns, IdBWhole, IdAGone, IdAUnch, IdANoStamp, IdARuns, IdAWhole, IdARestored,
    IdDFix, IdDWalk, IdDRuns, IdDWhole]);
  TDUnitX.RegisterTestFixture(TDLT4fs9ResolverStampAbsentIsStaleTest);

end.
