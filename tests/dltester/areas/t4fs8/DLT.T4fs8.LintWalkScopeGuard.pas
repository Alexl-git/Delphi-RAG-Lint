unit DLT.T4fs8.LintWalkScopeGuard;

/// <summary>Twin of run_lint_walk_scope_guard.ps1: a `lint <folder> --db` walk skips (and names) files that are not project members (the compile closure of the indexed .dpr), neither fixes nor reports them, never filters an EXPLICIT file target, and skips BEFORE the parse (a file locked exclusively is never opened, while a locked member is, which proves the lock takes effect).</summary>
/// <remarks>All 15 checks of the runner (setup, walk, report, explicit and the three lock controls), and that the run with the locked member ends in order. The fixture project is indexed through a manifest section (`index --all --config --only`) into a scratch DB; the lock is a TFileStream opened share-exclusive and held across the spawned engine run. No real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lint_walk_scope_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintWalkScopeGuardTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1WalkScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  LOCK_TIMEOUT_MS = 180000;
  EXIT_INCOMPLETE = 2;
  CHECK_LOCKED_EXIT = '4d and the run ends in order: exit 2, no FATAL';

const
  UnitBody = 'unit {NAME};'#10'interface'#10'procedure Touch;'#10'implementation'#10'procedure Touch;'#10'var X: Integer;'#10'begin'#10'  X := 1;'#10'  X := X;'#10 +
    '  Writeln(X);'#10'end;'#10'end.'#10;
  ProjDpr = 'program Proj;'#10'uses'#10'  InClosure in ''InClosure.pas'';'#10'begin'#10'  Touch;'#10'end.'#10;

procedure TDLT4fs8LintWalkScopeGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1WalkScopeCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-walkscope');
  try
    var Src: string:= Fx.P('src');
    S8WriteAscii(TPath.Combine(Src, 'InClosure.pas'), UnitBody.Replace('{NAME}', 'InClosure'));
    S8WriteAscii(TPath.Combine(Src, 'OutOfClosure.pas'), UnitBody.Replace('{NAME}', 'OutOfClosure'));
    S8WriteAscii(TPath.Combine(Src, 'Proj.dpr'), ProjDpr);
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    S8WriteAscii(Manifest, '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": [ { "name": "SecWalk", "db": "walk.sqlite", "include": ["src/Proj.dpr"] } ] }'#10'}');
    var Db: string:= TT4fDb.Guard(Fx.P('out\walk.sqlite'));
    TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecWalk', '--jobs', '1']);
    if not TFile.Exists(Db) then raise EArgumentException.Create('FATAL: index did not produce ' + Db);

    // PRECONDITION: if both files landed in the index the fixture proves nothing
    var Idx: string:= TT3.Go(Fx, ['sql', '--query', 'SELECT path FROM files', '--db', Db]).StdOut;
    FRec.Add('SETUP: InClosure.pas IS in the compile closure', S8Match(Idx, 'InClosure\.pas'));
    FRec.Add('SETUP: OutOfClosure.pas is NOT in the closure', not S8Match(Idx, 'OutOfClosure\.pas'), 'if it were indexed, every assertion below would be vacuous');

    // CONTROL 1 -- the WALK skips the out-of-closure file, and SAYS so
    var Walk: TDLProcResult:= TT3.Go(Fx, ['lint', Src, '--db', Db, '--fix']);
    var WalkAll: string:= Walk.StdOut + Walk.StdErr;
    FRec.Add('WALK: an edit is still produced for the in-closure unit', S8Match(Walk.StdOut, 'InClosure\.pas'), 'the filter must not disarm autofix entirely');
    FRec.Add('WALK: NO edit is produced for the out-of-closure unit', not S8MatchMulti(Walk.StdOut, '^File: .*OutOfClosure\.pas'));
    FRec.Add('WALK: the skip is REPORTED, not silent', S8Match(WalkAll, 'not a project member|NOT reported|were NOT rewritten'));
    FRec.Add('WALK: and it names the file it skipped', S8Match(WalkAll, 'OutOfClosure\.pas'));
    FRec.Add('WALK: the fixable count reflects the SCOPED set', S8MatchMulti(Walk.StdOut, '^autofix: 1 fixable finding'), S8FirstLineMatching(Walk.StdOut, 'autofix:'));

    // CONTROL 2 -- the WALK does not REPORT non-members either
    var Plain: TDLProcResult:= TT3.Go(Fx, ['lint', Src, '--db', Db]);
    FRec.Add('REPORT: the in-closure file IS still reported', S8Match(Plain.StdOut, 'InClosure\.pas:\d+:\d+'));
    FRec.Add('REPORT: the out-of-closure file is NOT reported', not S8Match(Plain.StdOut, 'OutOfClosure\.pas:\d+:\d+'));
    FRec.Add('REPORT: and the skip is NAMED, not silent', S8Match(Plain.StdErr, 'not a project member') or S8Match(Plain.StdOut, 'not a project member'));

    // CONTROL 3 -- an EXPLICIT file target is NEVER filtered
    var One: TDLProcResult:= TT3.Go(Fx, ['lint', TPath.Combine(Src, 'OutOfClosure.pas'), '--db', Db, '--fix']);
    FRec.Add('EXPLICIT: pointing at the very same file DOES offer the fix', S8Match(One.StdOut, 'OutOfClosure\.pas'));
    FRec.Add('EXPLICIT: and nothing is reported as skipped', not S8Match(One.StdErr, 'were NOT rewritten'));

    // CONTROL 4 -- the skip happens BEFORE THE PARSE: an exclusive lock separates "never opened" from "parsed and dropped"
    var LockOut: string;
    var Lock: TFileStream:= TFileStream.Create(TPath.Combine(Src, 'OutOfClosure.pas'), fmOpenRead or fmShareExclusive);
    try
      var R: TDLProcResult:= TT3.Go(Fx, ['lint', Src, '--db', Db]);
      LockOut:= R.StdOut + R.StdErr;
    finally
      Lock.Free;
    end;
    FRec.Add('4a LOCKED NON-MEMBER: the walk never opened it (no SKIP line)', not S8MatchMulti(LockOut, 'SKIP .*OutOfClosure\.pas'));
    FRec.Add('4b and the in-closure finding is still reported', S8Match(LockOut, 'InClosure\.pas:\d+:\d+'));
    var LockIn: string;
    var LockInExit: Integer;
    Lock:= TFileStream.Create(TPath.Combine(Src, 'InClosure.pas'), fmOpenRead or fmShareExclusive);
    try
      var R2: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', Src, '--db', Db], Fx.Work, LOCK_TIMEOUT_MS);
      LockIn    := R2.StdOut + R2.StdErr;
      LockInExit:= R2.ExitCode;
    finally
      Lock.Free;
    end;
    FRec.Add('4c POSITIVE CONTROL: locking a MEMBER does produce a SKIP line', S8MatchMulti(LockIn, 'SKIP .*InClosure\.pas'));
    FRec.Add(CHECK_LOCKED_EXIT, (LockInExit = EXIT_INCOMPLETE) and not LockIn.Contains('FATAL'), 'exit ' + LockInExit.ToString);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintWalkScopeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintWalkScopeGuardTest.T1WalkScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WalkScopeCheck', ['SETUP: InClosure.pas IS in the compile closure', 'SETUP: OutOfClosure.pas is NOT in the closure',
    'WALK: an edit is still produced for the in-closure unit', 'WALK: NO edit is produced for the out-of-closure unit', 'WALK: the skip is REPORTED, not silent',
    'WALK: and it names the file it skipped', 'WALK: the fixable count reflects the SCOPED set', 'REPORT: the in-closure file IS still reported',
    'REPORT: the out-of-closure file is NOT reported', 'REPORT: and the skip is NAMED, not silent', 'EXPLICIT: pointing at the very same file DOES offer the fix',
    'EXPLICIT: and nothing is reported as skipped', '4a LOCKED NON-MEMBER: the walk never opened it (no SKIP line)', '4b and the in-closure finding is still reported',
    '4c POSITIVE CONTROL: locking a MEMBER does produce a SKIP line', CHECK_LOCKED_EXIT]);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintWalkScopeGuardTest);

end.
