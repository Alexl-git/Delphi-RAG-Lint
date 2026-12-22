unit DLT.V220docrefuse.CalleeUnit;

/// <summary>2.2 DOCREFUSE: the outbound E-DOC-REFUSE guard judges a lost `Calls:` entry by the CALLER's build,
/// not by inactive code in the CALLEE's unit.</summary>
/// <remarks>Measured on the SELFLINT2 repro: 16 declarations (295 on a copy without third_party\) were refused
/// because their stored `Calls:` named a System.SysUtils routine (Sleep/1, Trim, Format/2 ...) the regeneration
/// renamed or dropped, and System.SysUtils.pas -- held by the index -- carries POSIX/MACOS branches whose text
/// names those routines. That text cannot hide a call made by a routine in ANOTHER unit; only an inactive branch
/// of the caller's own file can (DOC-REAP-FIX B7, DLT.Doc2.ReapCrossProject). Fixture: uLib (Helper, Old, and an
/// inactive branch naming Old) and uCall: Caller (no longer calls Old), Guarded (its call to Old is compiled
/// out -- positive control, still refused) and Orphan (names uMissing, which no index holds -- still refused).
/// Category v220docrefuse.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Outbound refuse guard: callee-unit inactive code is no evidence (DOCREFUSE).</summary>
  [TestFixture]
  [Category('v220docrefuse')]
  TDLV220docrefuseCalleeUnitTest = class
  strict private
    FFx: TD4Fx;
    FOut: string;
    FText: string;
    FDrift: string;
    class function CallLines: TArray<string>; static;
    class function LibLines: TArray<string>; static;
    function BlockOf(const pName: string): string;
  public
    /// <summary>Stages uCall + uLib, indexes, runs `doc-drift` on Caller and `document --unit uCall --apply`.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Caller is not refused: uLib's inactive branch naming Old does not hide Caller's (gone) call.</summary>
    [Test] procedure CallerNotRefused;
    /// <summary>Caller's block is rewritten: uLib.Old is reaped, uLib.Helper stays.</summary>
    [Test] procedure CallerBlockReaped;
    /// <summary>The checker offers Caller's stale block as fixable (no "not auto-fixed").</summary>
    [Test] procedure CheckerOffersCallerAsFixable;
    /// <summary>POSITIVE CONTROL: Guarded's call to Old sits in an inactive branch of its own body -- refused, kept.</summary>
    [Test] procedure GuardedStillRefused;
    /// <summary>POSITIVE CONTROL: Orphan names uMissing, a unit no index holds -- refused, kept.</summary>
    [Test] procedure OrphanStillRefused;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

class function TDLV220docrefuseCalleeUnitTest.LibLines: TArray<string>;
begin
  Result:= [
    'unit uLib;', 'interface', 'procedure Helper;', 'procedure Old;',
    '{$IFDEF DL_V220_NEVER_DEFINED}', 'procedure Old(pA: Integer);', '{$ENDIF}',
    'implementation', 'procedure Helper;', 'begin', 'end;', 'procedure Old;', 'begin', 'end;', 'end.'];
end;

class function TDLV220docrefuseCalleeUnitTest.CallLines: TArray<string>;
begin
  Result:= [
    'unit uCall;', 'interface', 'uses uLib;',
    '/// <summary>Caller hand summary.</summary>', '/// <remarks>', '/// <!-- drag-lint:auto BEGIN -->',
    '/// <para>Calls: uLib.Helper, uLib.Old</para>', '/// <!-- drag-lint:auto END -->', '/// </remarks>',
    'procedure Caller;',
    '/// <summary>Guarded hand summary.</summary>', '/// <remarks>', '/// <!-- drag-lint:auto BEGIN -->',
    '/// <para>Calls: uLib.Helper, uLib.Old</para>', '/// <!-- drag-lint:auto END -->', '/// </remarks>',
    'procedure Guarded;',
    '/// <summary>Orphan hand summary.</summary>', '/// <remarks>', '/// <!-- drag-lint:auto BEGIN -->',
    '/// <para>Calls: uLib.Helper, uMissing.Thing</para>', '/// <!-- drag-lint:auto END -->', '/// </remarks>',
    'procedure Orphan;',
    'implementation',
    'procedure Caller;', 'begin', '  Helper;', 'end;',
    'procedure Guarded;', 'begin', '  Helper;', '  {$IFDEF DL_V220_NEVER_DEFINED}', '  Old;', '  {$ENDIF}', 'end;',
    'procedure Orphan;', 'begin', '  Helper;', 'end;',
    'end.'];
end;

function TDLV220docrefuseCalleeUnitTest.BlockOf(const pName: string): string;
begin
  Result:= TD4.Block(FText, '^procedure ' + pName + ';');
end;

procedure TDLV220docrefuseCalleeUnitTest.SetupFixture;
var
  Ec: Integer;
begin
  FFx:= TD4.Stage('drefuse', 'uCall', CallLines);
  TD4.AddUnit(FFx, 'uLib', LibLines);
  TD4.Reindex(FFx);
  FDrift:= TD4.Run(FFx, ['doc-drift', '--qname', 'uCall.Caller', '--db', FFx.Db], Ec);
  { TD4.Run, not TD4.Doc: the REFUSED lines go to stderr, and a stdout-only capture made CallerNotRefused pass on base. }
  FOut:= TD4.Run(FFx, ['document', '--unit', FFx.Pas, '--apply', '--no-backup', '--db', FFx.Db], Ec);
  FText:= TD1.Get(FFx.Pas);
end;

procedure TDLV220docrefuseCalleeUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLV220docrefuseCalleeUnitTest.CallerNotRefused;
begin
  Assert.IsFalse(TD1.M(FOut, 'REFUSED uCall\.Caller\b'), FOut);
end;

procedure TDLV220docrefuseCalleeUnitTest.CallerBlockReaped;
begin
  Assert.IsTrue(TD1.M(BlockOf('Caller'), 'Calls: uLib\.Helper') and not TD1.M(BlockOf('Caller'), 'uLib\.Old'),
    BlockOf('Caller') + #10 + FOut);
end;

procedure TDLV220docrefuseCalleeUnitTest.CheckerOffersCallerAsFixable;
begin
  Assert.IsTrue(TD1.M(FDrift, 'ddFactsBlockStale') and not TD1.M(FDrift, 'not auto-fixed'), FDrift);
end;

procedure TDLV220docrefuseCalleeUnitTest.GuardedStillRefused;
begin
  Assert.IsTrue(TD1.M(FOut, 'REFUSED uCall\.Guarded\b.*uLib\.Old') and TD1.M(BlockOf('Guarded'), 'uLib\.Old'),
    BlockOf('Guarded') + #10 + FOut);
end;

procedure TDLV220docrefuseCalleeUnitTest.OrphanStillRefused;
begin
  Assert.IsTrue(TD1.M(FOut, 'REFUSED uCall\.Orphan\b.*uMissing\.Thing') and TD1.M(BlockOf('Orphan'), 'uMissing\.Thing'),
    BlockOf('Orphan') + #10 + FOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220docrefuseCalleeUnitTest);

end.
