unit DLT.T4as1.LintallCyclesSection;

/// <summary>Twin of run_lintall_cycles_section.ps1: the lint-all text report opens with a "circular unit dependencies" section naming a real cycle (the ordinary circular-uses finding survives below it), says "none detected across N file(s) scanned" for a clean project, says NOT CHECKED (never "none detected") when the rule is disabled, and the section does not leak into --format json.</summary>
/// <remarks>The 8 checks of the runner, and one of 2.13 for a run in which the rule is off. Fixtures: docs\examples\circular-uses-demo (a cycle) and tests\fixtures\reconcile (clean), the *.pas copied into scratch folders as the runner does; the engine is SPAWNED, reports are --output files. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintall_cycles_section.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1LintallCyclesSectionTest = class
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
    procedure T1CyclesSectionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4as1.Common;

/// <summary>Copies the *.pas of a repo folder into a scratch folder of the fixture and indexes it.</summary>
function Prep(pFx: TC4Fx; const pName, pRepoSrc: string): string;
begin
  Result:= pFx.P(pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pRepoSrc), '*.pas') do
    TFile.Copy(F, TPath.Combine(Result, ExtractFileName(F)), True);
  TT4.Go(pFx, ['index', Result, '--db', TPath.Combine(Result, 't.sqlite')]);
end;

/// <summary>The lint-all text report of a prepared folder.</summary>
function Report(pFx: TC4Fx; const pDir: string; const pExtra: array of string): string;
begin
  var Rep: string:= TPath.Combine(pDir, 'rep.txt');
  var A: TArray<string>:= ['lint-all', '--db', TPath.Combine(pDir, 't.sqlite'), '--output', Rep];
  for var S: string in pExtra do
    A:= A + [S];
  TT4.Go(pFx, A);
  Result:= (if TFile.Exists(Rep) then TFile.ReadAllText(Rep) else '');
end;

procedure TDLT4as1LintallCyclesSectionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1cycsec');
  try
    var Cyc: string:= Prep(Fx, 'withcycle', 'docs\examples\circular-uses-demo');
    var R1: string:= Report(Fx, Cyc, []);
    FRec.Add('the section is at the TOP of the report', TRegEx.IsMatch(R1, '^circular unit dependencies'), 'head: ' + R1.Substring(0, Length(R1) div 20));  // dl:ok magic-literal@ba5f -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('a real cycle is NAMED in the section', TRegEx.IsMatch(R1, 'circular unit dependencies[\s\S]{0,400}?Circular unit dependency among'));
    FRec.Add('the ordinary finding line SURVIVES below it', TRegEx.IsMatch(R1, '\[warning\]\s+circular-uses:'), 'the finding must remain for --fail-on and counts');
    FRec.Add('it does NOT claim none detected when a cycle exists', not R1.Contains('none detected'));

    var Non: string:= Prep(Fx, 'nocycle', 'tests\fixtures\reconcile');
    var R2: string:= Report(Fx, Non, []);
    FRec.Add('a clean project says none detected, with the denominator', TRegEx.IsMatch(R2, 'none detected across \d+ file\(s\) scanned'));

    var Cfg: string:= TPath.Combine(Cyc, 'cfg.json');
    TFile.WriteAllText(Cfg, '{ "disabled": ["circular-uses"] }'#13#10, TEncoding.ASCII);
    var R3: string:= Report(Fx, Cyc, ['--config', Cfg]);
    FRec.Add('a DISABLED rule reports NOT CHECKED', R3.Contains('NOT CHECKED'));
    FRec.Add('a DISABLED rule does NOT say none detected', not R3.Contains('none detected'), 'absence of a check must not read as success');

    { circular-uses is off by default since 2.13: the section still says how many circles there are and which verb lists them }
    TDLProcess.PlainDefaults:= True;
    try
      var R4: string:= Report(Fx, Cyc, []);
      FRec.Add('without the rule the section names the number of circles', TRegEx.IsMatch(R4, 'NOT CHECKED[^\r\n]*form [1-9]\d* circle\(s\); drag-lint cycles --db'),
        'head: ' + R4.Substring(0, Length(R4) div 4));
    finally
      TDLProcess.PlainDefaults:= False;
    end;

    var J: string:= TT4.Go(Fx, ['lint-all', '--db', TPath.Combine(Cyc, 't.sqlite'), '--format', 'json']).StdOut;
    FRec.Add('the section did not leak into --format json', not J.Contains('circular unit dependencies'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1LintallCyclesSectionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1LintallCyclesSectionTest.T1CyclesSectionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclesSectionCheck', ['the section is at the TOP of the report', 'a real cycle is NAMED in the section', 'the ordinary finding line SURVIVES below it',
    'it does NOT claim none detected when a cycle exists', 'a clean project says none detected, with the denominator', 'a DISABLED rule reports NOT CHECKED',
    'a DISABLED rule does NOT say none detected', 'without the rule the section names the number of circles', 'the section did not leak into --format json']);
  TDUnitX.RegisterTestFixture(TDLT4as1LintallCyclesSectionTest);

end.
