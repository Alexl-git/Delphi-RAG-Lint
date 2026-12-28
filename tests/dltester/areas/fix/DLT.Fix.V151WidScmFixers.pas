unit DLT.Fix.V151WidScmFixers;

/// <summary>The three 1.51 WID/SCM fixers (empty-finally, format-string-not-formatted, shared-marker-legacy-shape)
/// produce exactly their .expected file.</summary>
/// <remarks>Twin of tests\autofix\run_v151_wid_scm_fixers.ps1 (3 checks -> 3 tests, same expectations, ordinal
/// compare like -ceq). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_v151_wid_scm_fixers.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixV151WidScmTest = class
  public
    /// <summary>`lint --fix --fix-rule ID --apply --no-backup` gives the .expected bytes of the rule's folder.</summary>
    /// <param name="pId">Rule id (the folder is tests\autofix\v151-WID-SCM-ID).</param>
    [Test]
    [TestCase('empty-finally', 'empty-finally')]
    [TestCase('format-string-not-formatted', 'format-string-not-formatted')]
    [TestCase('shared-marker-legacy-shape', 'shared-marker-legacy-shape')]
    procedure FixerOutput(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

procedure TDLFixV151WidScmTest.FixerOutput(const pId: string);
begin
  var Work: string:= TDLWorkDir.New('v151wid');
  try
    var Dir: string:= 'tests\autofix\v151-WID-SCM-' + pId + '\';
    var Target: string:= TDLWorkDir.CopyInto(TFX.Fixture(Dir + pId + '.pas'), Work);
    { the fixture is named after the rule, not after its unit: it cannot be compiled }
    TDLEngine.Run(['lint', Target, '--fix', '--fix-rule', pId, '--apply', '--no-backup', '--no-compile-gate'], Work);
    Assert.AreEqual(TFile.ReadAllText(TFX.Fixture(Dir + pId + '.expected')), TFile.ReadAllText(Target), True,
      'output differs from ' + pId + '.expected');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixV151WidScmTest);

end.
