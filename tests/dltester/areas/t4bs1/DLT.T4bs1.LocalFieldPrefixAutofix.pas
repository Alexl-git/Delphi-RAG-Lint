unit DLT.T4bs1.LocalFieldPrefixAutofix;

/// <summary>Twin of run_local_field_prefix_autofix.ps1: `lint-all --rule local-field-prefix --fix --apply` renames F-prefixed LOCALS (declaration, assignment and use sites) when the config opts in with "autofix": ["local-field-prefix"], leaves a local named exactly F and one that would strip to a digit-leading name alone, and with "autofix_off" leaves the file untouched and SAYS why.</summary>
/// <remarks>Same 9 checks as the runner (7 opt-in + 2 autofix_off). Fixture fixtures\uLFP.pas.txt is the runner's here-string verbatim. DRAGLINT_RENAME_TEST_UNGATED=1 is set around the spawned engines only (as the runner sets it for its process), --rules-dir is the repo rules folder instead of the runner's $RulesDir default. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_local_field_prefix_autofix.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1LocalFieldPrefixAutofixTest = class
  strict private
    FRec: TC4Rec;
    function Setup(pFx: TC4Fx; const pDir, pConfig: string): string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LocalFieldPrefixAutofixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

/// <summary>Makes a scratch dir with the fixture unit, a config and its index; returns the unit path.</summary>
function TDLT4bs1LocalFieldPrefixAutofixTest.Setup(pFx: TC4Fx; const pDir, pConfig: string): string;
begin
  TT4.PutFix(pFx, 'uLFP.pas.txt', pDir + '\uLFP.pas');
  pFx.Put(pDir + '\cfg.json', pConfig);
  TT3.Go(pFx, ['index', pFx.P(pDir), '--db', pFx.P(pDir + '\fx.sqlite')]);
  Result:= pFx.P(pDir + '\uLFP.pas');
end;

procedure TDLT4bs1LocalFieldPrefixAutofixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1lfp');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    var OptIn: string:= Setup(Fx, 'optin', '{ "autofix": ["local-field-prefix"] }');
    TT3.Go(Fx, ['lint-all', '--db', Fx.P('optin\fx.sqlite'), '--rules-dir', Rules, '--config', Fx.P('optin\cfg.json'), '--rule', 'local-field-prefix',
      '--fix', '--apply', '--no-backup']);
    var After: string:= TFile.ReadAllText(OptIn);
    FRec.Add('declaration renamed (FHandle -> Handle)', TT4.RxC(After, '(?m)^\s*Handle: Integer;'));
    FRec.Add('declaration renamed (FLastError -> LastError)', TT4.RxC(After, '(?m)^\s*LastError: string;'));
    FRec.Add('assignment site renamed', TT4.RxC(After, 'Handle := 1;'));
    FRec.Add('expression/use site renamed', TT4.RxC(After, 'Writeln\(Handle, LastError'));
    FRec.Add('no F-prefixed local survives', not TT4.RxC(After, '\bFHandle\b|\bFLastError\b'));
    FRec.Add('a local named exactly the prefix is left alone', TT4.RxC(After, '(?m)^\s*F: Integer;'));
    FRec.Add('a local stripping to a digit-leading name is left alone', TT4.RxC(After, '(?m)^\s*F1: Integer;'));

    var NoOptIn: string:= Setup(Fx, 'nooptin', '{ "autofix_off": ["local-field-prefix"] }');
    var Before2: string:= TFile.ReadAllText(NoOptIn);
    var Out2: string:= TT3.Go(Fx, ['lint-all', '--db', Fx.P('nooptin\fx.sqlite'), '--rules-dir', Rules, '--config', Fx.P('nooptin\cfg.json'),
      '--rule', 'local-field-prefix', '--fix', '--apply', '--no-backup']).Both;
    FRec.Add('with autofix_off the file is untouched', Before2 = TFile.ReadAllText(NoOptIn));
    FRec.Add('and it SAYS why (autofix_off)', TT4.Rx(Out2, 'autofix_off'), Out2);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT4bs1LocalFieldPrefixAutofixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1LocalFieldPrefixAutofixTest.T1LocalFieldPrefixAutofixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LocalFieldPrefixAutofixCheck', ['declaration renamed (FHandle -> Handle)', 'declaration renamed (FLastError -> LastError)',
    'assignment site renamed', 'expression/use site renamed', 'no F-prefixed local survives', 'a local named exactly the prefix is left alone',
    'a local stripping to a digit-leading name is left alone', 'with autofix_off the file is untouched', 'and it SAYS why (autofix_off)']);
  TDUnitX.RegisterTestFixture(TDLT4bs1LocalFieldPrefixAutofixTest);

end.
