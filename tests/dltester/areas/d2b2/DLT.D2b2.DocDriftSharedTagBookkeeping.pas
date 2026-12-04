unit DLT.D2b2.DocDriftSharedTagBookkeeping;

/// <summary>A dl:shared unit's facts block written from project A does not read as doc-drift under project B (run_doc_drift_shared_tag_bookkeeping.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_shared_tag_bookkeeping.ps1 (10 checks -> 10 tests). Category d2b2.
/// YADF false positive #1: ReconcileContent appends the run's own project tag, so a stored `[A]Go` must not
/// differ from a reconciled `[A,B]Go`. Controls: ghost entry, missing caller, convergence after apply.
/// Doc-drift staleness is reported as doc-drift or doc-engine-refresh (1.61 DOCDRIFT), so both rules are linted.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Project-tag bookkeeping of shared doc blocks.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocDriftSharedTagBookkeepingTest = class
  strict private
    FWork: string;
    FDbsExist: Boolean;
    FTagged: Boolean;
    FSilentA: Boolean;
    FSilentB: Boolean;
    FGhostB: Boolean;
    FGhostA: Boolean;
    FMissingA: Boolean;
    FMissingB: Boolean;
    FConvB: Boolean;
    FConvA: Boolean;
  public
    /// <summary>Runs the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>0. sanity: both DBs exist.</summary>
    [Test] procedure SanityDbsExist;
    /// <summary>1. sanity: the block is in the TAGGED regime.</summary>
    [Test] procedure SanityTaggedRegime;
    /// <summary>2. FIX: DoIt block written from B is silent under A.</summary>
    [Test] procedure FixSilentUnderA;
    /// <summary>2b. DoIt block written from B is silent under B.</summary>
    [Test] procedure FixSilentUnderB;
    /// <summary>3a. CONTROL: ghost [b] entry is reported under B.</summary>
    [Test] procedure GhostReportedUnderB;
    /// <summary>3b. ghost [b] entry is silent under A (foreign tag).</summary>
    [Test] procedure GhostSilentUnderA;
    /// <summary>4. CONTROL: a block lacking the real caller is reported under A.</summary>
    [Test] procedure MissingCallerReportedUnderA;
    /// <summary>4b. and under B.</summary>
    [Test] procedure MissingCallerReportedUnderB;
    /// <summary>5a. after document --apply --db B: B silent.</summary>
    [Test] procedure ConvergedSilentB;
    /// <summary>5b. after document --apply --db B: A silent.</summary>
    [Test] procedure ConvergedSilentA;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  THING = 'unit thing; // dl:shared SecA, SecB'#10'interface'#10'type'#10'  TThing = class'#10'  public'#10 +
    '    procedure DoIt;'#10'    procedure Other;'#10'  end;'#10'implementation'#10'procedure TThing.DoIt;'#10'begin'#10'end;'#10 +
    'procedure TThing.Other;'#10'begin'#10'end;'#10'end.'#10;
  USER = 'unit user;'#10'interface'#10'procedure Go;'#10'implementation'#10'uses'#10'  thing;'#10'procedure Go;'#10 +
    'var'#10'  T: TThing;'#10'begin'#10'  T := TThing.Create;'#10'  T.DoIt;'#10'  T.Free;'#10'end;'#10'end.'#10;
  ONLY = 'unit only;'#10'interface'#10'procedure Go2;'#10'implementation'#10'uses'#10'  thing;'#10'procedure Go2;'#10 +
    'var'#10'  T: TThing;'#10'begin'#10'  T := TThing.Create;'#10'  T.DoIt;'#10'  T.Free;'#10'end;'#10'end.'#10;
  CONFIG = '{'#13#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#13#10 +
    '  "indexes": {'#13#10'    "outDir": "out",'#13#10'    "sections": ['#13#10 +
    '      { "name": "SecA", "db": "a.sqlite", "include": ["shared", "common"] },'#13#10 +
    '      { "name": "SecB", "db": "b.sqlite", "include": ["shared", "common", "bside"] }'#13#10'    ]'#13#10'  }'#13#10'}'#13#10;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b2sharedtag');
  for var D: string in ['shared', 'common', 'bside'] do
    TDirectory.CreateDirectory(FWork + '\' + D);
  var ThingFile: string:= FWork + '\shared\thing.pas';
  TD1.Put(ThingFile, THING);
  TD1.Put(FWork + '\common\user.pas', USER);  // dl:ok duplicate-code@75c9 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
  TD1.Put(FWork + '\bside\only.pas', ONLY);
  var Cfg: string:= FWork + '\manifest.drag-lint.json';
  TFile.WriteAllText(Cfg, CONFIG, TEncoding.ASCII);
  var DbA: string:= FWork + '\out\a.sqlite';
  var DbB: string:= FWork + '\out\b.sqlite';
  var Reindex: TProc:= procedure
    begin
      TD1.Spawn(['index', '--all', '--config', Cfg, '--only', 'SecA', '--jobs', '1'], FWork);
      TD1.Spawn(['index', '--all', '--config', Cfg, '--only', 'SecB', '--jobs', '1'], FWork);
    end;
  var Reports: TFunc<string, Boolean>:= function(pDb: string): Boolean
    begin
      var O: string:= TD1.Spawn(['lint', ThingFile, '--db', pDb, '--project-rules', '--rule', 'doc-drift'], FWork).Both +
        TD1.Spawn(['lint', ThingFile, '--db', pDb, '--project-rules', '--rule', 'doc-engine-refresh'], FWork).Both;
      Result:= TD1.M(O, 'thing\.pas:\d+:\d+\s+\[\w+\]\s+(doc-drift|doc-engine-refresh)\b');
    end;
  Reindex();
  FDbsExist:= TFile.Exists(DbA) and TFile.Exists(DbB);
  TD1.Spawn(['document', '--qname', 'thing.TThing.DoIt', '--db', DbA, '--apply'], FWork);
  TD1.Spawn(['document', '--qname', 'thing.TThing.DoIt', '--db', DbB, '--apply'], FWork);
  Reindex();
  var Blk: string:= TD1.Get(ThingFile);
  FTagged:= TD1.M(Blk, '\[b\]');
  FSilentA:= not Reports(DbA);
  FSilentB:= not Reports(DbB);
  TD1.Put(ThingFile, TRegEx.Replace(Blk, 'Called from: ', 'Called from: [b]ghost.Go, ', [roIgnoreCase]));
  Reindex();
  FGhostB:= Reports(DbB);
  FGhostA:= not Reports(DbA);
  TD1.Put(ThingFile, TRegEx.Replace(Blk, '^\s*///\s*<para>Called from:[^\r\n]*\r?\n', '', [roMultiLine, roIgnoreCase]));
  Reindex();
  FMissingA:= Reports(DbA);
  FMissingB:= Reports(DbB);
  TD1.Spawn(['document', '--qname', 'thing.TThing.DoIt', '--db', DbB, '--apply'], FWork);
  Reindex();
  FConvB:= not Reports(DbB);
  FConvA:= not Reports(DbA);
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.SanityDbsExist;
begin
  Assert.IsTrue(FDbsExist, 'a.sqlite / b.sqlite missing');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.SanityTaggedRegime;
begin
  Assert.IsTrue(FTagged, 'the block carries no [b] entry');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.FixSilentUnderA;
begin
  Assert.IsTrue(FSilentA, 'DoIt block written from B reported under A');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.FixSilentUnderB;
begin
  Assert.IsTrue(FSilentB, 'DoIt block written from B reported under B');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.GhostReportedUnderB;
begin
  Assert.IsTrue(FGhostB, 'ghost [b] entry not reported under B');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.GhostSilentUnderA;
begin
  Assert.IsTrue(FGhostA, 'ghost [b] entry reported under A');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.MissingCallerReportedUnderA;
begin
  Assert.IsTrue(FMissingA, 'block lacking the real caller not reported under A');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.MissingCallerReportedUnderB;
begin
  Assert.IsTrue(FMissingB, 'block lacking the real caller not reported under B');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.ConvergedSilentB;
begin
  Assert.IsTrue(FConvB, 'B still reports after document --apply --db B');
end;

procedure TDLD2b2DocDriftSharedTagBookkeepingTest.ConvergedSilentA;
begin
  Assert.IsTrue(FConvA, 'A still reports after document --apply --db B');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocDriftSharedTagBookkeepingTest);

end.
