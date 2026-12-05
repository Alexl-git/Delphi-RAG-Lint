unit DLT.T2c2.ContextStaleAnchor;

/// <summary>`context` Impl slice anchor check: a fresh index slices the TARGET body with no warning; when the source
/// moved after indexing (routines swapped) the bundle refuses to print another routine's body, says
/// STALE INDEX and names the reindex remedy, as a stale-anchor chunk; an unrelated edit below the target
/// (index still anchored) does not cause a false refusal.</summary>
/// <remarks>Twin of tests\autotest\run_context_stale_anchor.ps1 (7 checks -> 7 tests, same expectations; the
/// fixture file is rewritten in place between bundles exactly as in the runner). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_stale_anchor.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextStaleAnchorTest = class
  strict private
    FDb: string;
    FFresh: string;
    FStale: string;
    FBelow: string;
  public
    /// <summary>Indexes the fixture, then rewrites it to build the fresh, stale and edited-below bundles.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>P1 POSITIVE CONTROL a fresh index slices the TARGET body.</summary>
    [Test] procedure FreshSlicesTargetBody;
    /// <summary>P2 POSITIVE CONTROL a fresh index carries no stale warning.</summary>
    [Test] procedure FreshHasNoWarning;
    /// <summary>T1 a stale anchor does not print another routine's body.</summary>
    [Test] procedure StaleDoesNotPrintOtherBody;
    /// <summary>T2 a stale anchor says STALE INDEX and names the reindex remedy.</summary>
    [Test] procedure StaleWarnsLoudly;
    /// <summary>T3 the refusal is a stale-anchor chunk.</summary>
    [Test] procedure StaleIsAnAnchorChunk;
    /// <summary>T4 an edit below the target still slices the target (no false refusal).</summary>
    [Test] procedure EditBelowStillSlices;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c2.Common;

const
  HEAD_TEXT = '''
    unit uStale;

    interface

    type
      TWorker = class(TObject)
      public
        function FirstRoutine: Integer;
        function TargetRoutine: Integer;
      end;

    implementation
    ''';
  BODIES_TEXT = '''
    function TWorker.FirstRoutine: Integer;
    begin
      Result := 111; // FIRST_BODY_MARK
    end;

    function TWorker.TargetRoutine: Integer;
    begin
      Result := 222; // TARGET_BODY_MARK
    end;

    end.
    ''';
  SHIFTED_TEXT = '''
    function TWorker.TargetRoutine: Integer;
    begin
      Result := 222; // TARGET_BODY_MARK
    end;

    function TWorker.FirstRoutine: Integer;
    begin
      Result := 111; // FIRST_BODY_MARK
    end;

    end.
    ''';
  TASK = 'modify uStale.TWorker.TargetRoutine';

procedure TDLT2c2ContextStaleAnchorTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ContextStaleAnchor', Src);
  FDb:= TPath.Combine(Dir, 'fx.sqlite');
  TC2.Put(Src, 'uStale.pas', HEAD_TEXT + #10 + BODIES_TEXT);
  TC2.Index(Src, FDb, Dir);
  FFresh:= TC2.Ctx(FDb, TASK, [], Dir).StdOut;
  TC2.Put(Src, 'uStale.pas', HEAD_TEXT + #10 + SHIFTED_TEXT);
  FStale:= TC2.Ctx(FDb, TASK, [], Dir).StdOut;
  TC2.Put(Src, 'uStale.pas', HEAD_TEXT + #10 + BODIES_TEXT);
  TC2.Index(Src, FDb, Dir);
  TC2.Put(Src, 'uStale.pas', HEAD_TEXT + #10 + BODIES_TEXT + #10 + '// trailing comment added after indexing' + #10);
  FBelow:= TC2.Ctx(FDb, TASK, [], Dir).StdOut;
end;

procedure TDLT2c2ContextStaleAnchorTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2c2ContextStaleAnchorTest.FreshSlicesTargetBody;
begin
  Assert.IsTrue(TC2.Has(FFresh, 'TARGET_BODY_MARK'), 'fresh bundle has no target body (' + FFresh.Length.ToString + ' bytes)');
end;

procedure TDLT2c2ContextStaleAnchorTest.FreshHasNoWarning;
begin
  Assert.IsFalse(TC2.Has(FFresh, 'STALE INDEX'), 'the anchor check refuses a FRESH slice');
end;

procedure TDLT2c2ContextStaleAnchorTest.StaleDoesNotPrintOtherBody;
begin
  Assert.IsFalse(TC2.Has(FStale, 'FIRST_BODY_MARK'), 'the slice printed FirstRoutine code under TargetRoutine header');
end;

procedure TDLT2c2ContextStaleAnchorTest.StaleWarnsLoudly;
begin
  Assert.IsTrue(TC2.Has(FStale, 'STALE INDEX') and TC2.Has(FStale, 'reindex'), 'no loud warning in a ' + FStale.Length.ToString + '-byte bundle');
end;

procedure TDLT2c2ContextStaleAnchorTest.StaleIsAnAnchorChunk;
begin
  Assert.IsTrue(TC2.Has(FStale, 'stale-anchor'), 'no stale-anchor chunk kind');
end;

procedure TDLT2c2ContextStaleAnchorTest.EditBelowStillSlices;
begin
  Assert.IsTrue(TC2.Has(FBelow, 'TARGET_BODY_MARK') and not TC2.Has(FBelow, 'STALE INDEX'), 'an unrelated edit made the anchor check refuse a correct slice');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextStaleAnchorTest);

end.
