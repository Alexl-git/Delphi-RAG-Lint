unit DLT.T4e4.PeerScanBadRef;

/// <summary>1.68.3 TAILS (no PS runner): lint-all's `unused-public-symbol` peer-project scan survives a repository whose .dpr text yields a reference that is no path.</summary>
/// <remarks>The scan reads `in '...'` references out of every .dpr / .dproj under the repository root (the folder holding .git). The regex also matches multi-line string literals, so a reference can hold line breaks; TPath.Combine raised EInOutArgumentException ("Invalid characters in path") and lint-all died with exit 3 in its project-rules phase (tests\autotest\run_lint_own_roots.ps1 inside the repo tree, not on a copy outside it). The twin indexes the tracked fixture tests\fixtures\own-roots INTO a scratch DB (so the scan root is this repository) and runs the one rule. RED = the pre-fix engine: exit 3 and FATAL on stderr.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Peer scan vs a non-path reference.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4PeerScanBadRefTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the verbs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PeerScanBadRefCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4e4.Common;

const
  CHK_INDEX = 'the tracked fixture indexes into a scratch DB';
  CHK_NOCRASH = 'lint-all --rule unused-public-symbol on a repository tree does not die on a non-path reference';
  CHK_CONTROL = 'POSITIVE CONTROL: the rule ran (it reports the fixture''s unused public symbol)';

procedure TDLT4e4PeerScanBadRefTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4peerscanbadref');
  // the runner's layout: the DB sits in the fixture's own _D-RAG home INSIDE the repository (that is what resolves the own project); deleted in the finally
  var Db: string:= TDLPaths.Repo('tests\fixtures\own-roots\proj\_D-RAG\PeerScanBadRef.sqlite');
  try
    DeleteFile(Db);  // SysUtils.DeleteFile: False (no raise) when the file is absent, unlike TFile.Delete  // dl:ok ignored-must-use-result@eb33 -- REVIEWED 2026-12-11 INT-1683: best-effort scratch cleanup; False when the file is absent is fine
    var Ix: Integer:= TT4.Code(Fx, ['index', TDLPaths.Repo('tests\fixtures\own-roots'), '--db', Db]);
    FRec.Add(CHK_INDEX, Ix = 0, 'exit ' + IntToStr(Ix));
    // 1.69 LINTSCOPE excludes tests\fixtures from the repo's own lint scope; this check IS a fixture lint, so an explicit config (it wins over discovery) lifts the exclusion
    var Cfg: string:= Fx.P('no-exclude.json');
    TFile.WriteAllText(Cfg, '{ "exclude_paths": [] }');
    var Text: string:= TT4.Both(Fx, ['lint-all', '--db', Db, '--rule', 'unused-public-symbol', '--quiet', '--config', Cfg]);
    FRec.Add(CHK_NOCRASH, not ContainsText(Text, 'FATAL') and not ContainsText(Text, 'Invalid characters in path'), Copy(Text, 1, 300));  // dl:ok magic-literal@f213, large-magic-number@f213 -- REVIEWED 2026-12-11 INT-1683: 300 = length of the engine output echoed into the failure message
    FRec.Add(CHK_CONTROL, ContainsText(Text, 'unused-public-symbol'), Copy(Text, 1, 300));  // dl:ok magic-literal@581a, large-magic-number@581a -- REVIEWED 2026-12-11 INT-1683: 300 = length of the engine output echoed into the failure message
  finally
    DeleteFile(Db);  // dl:ok ignored-must-use-result@eb33 -- REVIEWED 2026-12-11 INT-1683: best-effort scratch cleanup; False when the file is absent is fine
    Fx.Free;
  end;
end;

procedure TDLT4e4PeerScanBadRefTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4PeerScanBadRefTest.T1PeerScanBadRefCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PeerScanBadRefCheck', [CHK_INDEX, CHK_NOCRASH, CHK_CONTROL]);
  TDUnitX.RegisterTestFixture(TDLT4e4PeerScanBadRefTest);

end.
