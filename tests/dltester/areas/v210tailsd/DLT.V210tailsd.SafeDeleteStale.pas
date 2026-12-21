unit DLT.V210tailsd.SafeDeleteStale;

/// <summary>2.1 TAILS21D (F01B tail): safe-delete's line deletes carry an anchor guard (the line must still
/// declare the symbol), so an index older than the file refuses instead of deleting whatever moved onto the
/// indexed lines, and `--apply` then reaches WriteFixerEdits' nothing-written refusal.</summary>
/// <remarks>Fixture tests\fixtures\refactor\refprev (RpUnit.RpDead, called by nobody). The index is built,
/// then two comment lines are inserted after `implementation`: RpDead's body moves down two lines and the
/// index does not know. Before the fix the apply deleted the comment and the routine header and left the
/// body (exit 0, "Deleted ... (1 file)").</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Stale safe-delete refuses whole; a fresh one still deletes.</summary>
  [TestFixture]
  [Category('v210tailsd')]
  TDLV210SafeDeleteStaleTest = class
  strict private
    FFx: TC4Fx;
    function Fixture(const pName: string; out pDb: string): string;
    function Run(const pDir: string; const pArgs: array of string): TDLProcResult;
  public
    /// <summary>Creates the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: on a current index --apply deletes the routine and its declaration.</summary>
    [Test] procedure C1_FreshIndexDeletes;
    /// <summary>On a stale index --apply writes nothing, says nothing-written and exits 1.</summary>
    [Test] procedure S1_StaleIndexRefusesNothingWritten;
    /// <summary>On a stale index --preview-json refuses stale-file.</summary>
    [Test] procedure S2_StaleIndexPreviewRefuses;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  Target = 'RpUnit.RpDead';
  Shift  = 'implementation'#13#10'{ shifted one }'#13#10'{ shifted two }';

procedure TDLV210SafeDeleteStaleTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v210-tailsd-sd');
end;

procedure TDLV210SafeDeleteStaleTest.TearDownFixture;
begin
  FFx.Free;
end;

{ A fresh copy of the fixture in pName with its index; returns the folder. }
function TDLV210SafeDeleteStaleTest.Fixture(const pName: string; out pDb: string): string;
begin
  FFx.CopyFixture('tests\fixtures\refactor\refprev', pName);
  Result:= TPath.Combine(FFx.Work, pName);
  pDb   := TPath.Combine(Result, 'p.sqlite');
  var R: TDLProcResult:= Run(Result, ['index', '--project', TPath.Combine(Result, 'RpProj.dproj'), '--db', TT4fDb.Guard(pDb)]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

function TDLV210SafeDeleteStaleTest.Run(const pDir: string; const pArgs: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= nil;
  for var A: string in pArgs do Args:= Args + [A];
  Result:= TT4S10.Eng(Args, pDir);
end;

procedure TDLV210SafeDeleteStaleTest.C1_FreshIndexDeletes;
begin
  var Db : string;
  var Dir: string:= Fixture('fresh', Db);
  var R: TDLProcResult:= Run(Dir, ['safe-delete', '--name', Target, '--db', Db, '--apply', '--no-compile-gate', '--no-backup']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  var Text: string:= TFile.ReadAllText(TPath.Combine(Dir, 'RpUnit.pas'));
  Assert.DoesNotContain(Text, 'RpDead', 'declaration and body are gone');
  Assert.DoesNotContain(Text, 'never called');
end;

procedure TDLV210SafeDeleteStaleTest.S1_StaleIndexRefusesNothingWritten;
begin
  var Db : string;
  var Dir: string:= Fixture('stale', Db);
  var UnitPath: string:= TPath.Combine(Dir, 'RpUnit.pas');
  TFile.WriteAllText(UnitPath, TFile.ReadAllText(UnitPath).Replace('implementation', Shift), TEncoding.ASCII);
  var Before: string:= TFile.ReadAllText(UnitPath);
  var R: TDLProcResult:= Run(Dir, ['safe-delete', '--name', Target, '--db', Db, '--apply', '--no-compile-gate', '--no-backup']);
  Assert.AreEqual(1, R.ExitCode, R.Both);
  Assert.Contains(R.Both, 'REFUSED (nothing-written)');
  Assert.AreEqual(Before, TFile.ReadAllText(UnitPath), 'the file must be unchanged');
end;

procedure TDLV210SafeDeleteStaleTest.S2_StaleIndexPreviewRefuses;
begin
  var Db : string;
  var Dir: string:= Fixture('stale-prev', Db);
  var UnitPath: string:= TPath.Combine(Dir, 'RpUnit.pas');
  TFile.WriteAllText(UnitPath, TFile.ReadAllText(UnitPath).Replace('implementation', Shift), TEncoding.ASCII);
  var R: TDLProcResult:= Run(Dir, ['safe-delete', '--name', Target, '--db', Db, '--preview-json']);
  Assert.AreEqual(2, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, '"stale-file"');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210SafeDeleteStaleTest);

end.
