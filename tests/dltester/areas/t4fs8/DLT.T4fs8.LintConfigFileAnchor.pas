unit DLT.T4fs8.LintConfigFileAnchor;

/// <summary>Twin of run_lint_config_file_anchor.ps1: `lint <file>` finds the drag-lint-lint.json beside the FILE (not the cwd): a config disabling empty-except is honoured from an unrelated cwd, disables only the rule it names (try-except-swallowed survives), and with the config removed the rule comes back (positive control).</summary>
/// <remarks>All 3 checks of the runner (C1, C3, C2 in the runner's order). Pure CLI on a private fixture folder; no database is involved. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lint_config_file_anchor.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintConfigFileAnchorTest = class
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
    procedure T1ConfigAnchorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  Fixture = 'unit uCfgAnchor;'#10#10'interface'#10#10'procedure Risky;'#10#10'implementation'#10#10'procedure Risky;'#10'begin'#10'  try'#10'    Risky;'#10'  except'#10'  end;'#10'end;'#10#10'end.'#10;

function RuleHits(const pText, pId: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if TRegEx.IsMatch(L, '\[\w+\]\s+' + TRegEx.Escape(pId) + ':') then Inc(Result);
end;

procedure TDLT4fs8LintConfigFileAnchorTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ConfigAnchorCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-cfganchor');
  try
    var Proj: string:= Fx.P('proj');
    var Neutral: string:= Fx.P('neutral');
    TDirectory.CreateDirectory(Proj);
    TDirectory.CreateDirectory(Neutral);
    Fx.Cwd:= Neutral;
    var Rules: string:= TDLPaths.Repo('rules');
    var Src: string:= TPath.Combine(Proj, 'uCfgAnchor.pas');
    S8WriteAscii(Src, Fixture);
    var Cfg: string:= TPath.Combine(Proj, 'drag-lint-lint.json');
    S8WriteAscii(Cfg, '{ "disabled": ["empty-except"] }');

    var WithCfg: string:= TT3.Go(Fx, ['lint', Src, '--rules-dir', Rules]).Both;
    FRec.Add('C1 a config beside the FILE is honoured from an unrelated cwd', RuleHits(WithCfg, 'empty-except') = 0,
      'empty-except is disabled in ' + Cfg + ' but still reported: ' + S8FirstLineMatching(WithCfg, 'empty-except'));
    FRec.Add('C3 the config disables ONLY the rule it names', RuleHits(WithCfg, 'try-except-swallowed') >= 1,
      'try-except-swallowed is not in the disabled list and must survive');

    // POSITIVE CONTROL: take the config away and the rule must come back
    TFile.Delete(Cfg);
    var NoCfg: string:= TT3.Go(Fx, ['lint', Src, '--rules-dir', Rules]).Both;
    FRec.Add('C2 CONTROL: with the config REMOVED, the same run reports the rule again', RuleHits(NoCfg, 'empty-except') >= 1,
      'the rule must be alive for C1 to mean anything');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintConfigFileAnchorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintConfigFileAnchorTest.T1ConfigAnchorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ConfigAnchorCheck', ['C1 a config beside the FILE is honoured from an unrelated cwd', 'C3 the config disables ONLY the rule it names',
    'C2 CONTROL: with the config REMOVED, the same run reports the rule again']);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintConfigFileAnchorTest);

end.
