unit DLT.T5cs3.PluginFixCommand;

/// <summary>Twin of tests\plugin\run_plugin_fix_command.ps1: the IDE "Fix it" command line for the with rules names --project, and a with fix with no project is refused (FixCommandTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.FixCommand.pas), plus the runner's three source anchors (FixMarker, StructureForm, the package).</summary>
/// <remarks>14 tests: the 10 checks of FixCommandTests.dpr (they replace the runner's one "over the real unit" check), the runner's positive control (the same program built by dcc64 over a stub unit with the old behaviour MUST fail; compile under the machine-wide dcc gate, TT4e6.GatedBat) and the runner's 3 source anchors. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_plugin_fix_command.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3PluginFixCommandTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks and the source anchors once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3PluginFixCommandCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4e6.Common,
  DragLint.Plugin.FixCommand;

const
  CHECKS = 14;
  FIX_LINE = 7;
  FIX_LINE_MAGIC = 3;

procedure Check(const AName: string; AOk: Boolean);
begin
  S3Check(AName, AOk);
end;

/// <summary>FixCommandTests.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;
begin
  Check('with-statement needs a project', FixRuleNeedsProject('with-statement'));
  Check('nested-with needs a project', FixRuleNeedsProject('nested-with'));
  Check('with-hides-outer-symbol needs a project', FixRuleNeedsProject('with-hides-outer-symbol'));
  Check('naming rule does not', not FixRuleNeedsProject('naming-convention'));
  Check('apply line names --project',
    FixCommandLine('e.exe', 'U.pas', 'x.sqlite', 'with-statement', FIX_LINE, True, 'P.dproj') =
    '"e.exe" lint --in "U.pas" --db "x.sqlite" --fix --fix-line 7 --fix-rule "with-statement" --project "P.dproj" --apply');
  Check('preview line names --project, no --apply',
    ContainsText(FixCommandLine('e.exe', 'U.pas', 'x.sqlite', 'nested-with', FIX_LINE, False, 'P.dproj'), '--project "P.dproj"') and
    not ContainsText(FixCommandLine('e.exe', 'U.pas', 'x.sqlite', 'nested-with', FIX_LINE, False, 'P.dproj'), '--apply'));
  Check('no project: no --project flag (other rules unchanged)',
    FixCommandLine('e.exe', 'U.pas', 'x.sqlite', 'magic-literal', FIX_LINE_MAGIC, True, '') =
    '"e.exe" lint --in "U.pas" --db "x.sqlite" --fix --fix-line 3 --fix-rule "magic-literal" --apply');
  Check('with fix, no project: blocked with a message', FixBlockedReason('with-statement', '') <> '');
  Check('with fix, project known: not blocked', FixBlockedReason('with-statement', 'P.dproj') = '');
  Check('other rule, no project: not blocked', FixBlockedReason('magic-literal', '') = '');
end;

/// <summary>The runner's section 2: the same program built over a stub unit with the old behaviour (no --project, no refusal) MUST fail.</summary>
procedure RunStubControl;
const
  STUB_BODY = #13#10'implementation'#13#10#13#10'uses'#13#10'  System.SysUtils,'#13#10'  System.StrUtils;'#13#10#13#10
    + 'function FixRuleNeedsProject(const pRule: string): Boolean;'#13#10'begin'#13#10'  Result:= False;'#13#10'end;'#13#10#13#10
    + 'function FixCommandLine(const pExe, pFileName, pDb, pRule: string; pLine1: Integer; pApply: Boolean;'#13#10
    + '  const pProject: string): string;'#13#10'begin'#13#10
    + '  Result:= Format(''"%s" lint --in "%s" --db "%s" --fix --fix-line %d --fix-rule "%s"%s'','#13#10
    + '    [pExe, pFileName, pDb, pLine1, pRule, IfThen(pApply, '' --apply'', '''')]);'#13#10'end;'#13#10#13#10
    + 'function FixBlockedReason(const pRule, pProject: string): string;'#13#10'begin'#13#10'  Result:= '''';'#13#10'end;'#13#10#13#10
    + 'function FixOutputForDialog(const pOutput: string; pMax: Integer): string;'#13#10'begin'#13#10'  Result:= Copy(pOutput, 1, pMax);'#13#10'end;'#13#10#13#10'end.'#13#10;
begin
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t5cs3fixcmd');
  try
    var Real: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.FixCommand.pas'), TEncoding.ASCII);
    var Impl: Integer:= Real.IndexOf(#13#10'implementation'#13#10);
    if Impl < 0 then
    begin
      Check('positive control: the stub (old behaviour) fails the test (no implementation section)', False);
      Exit;
    end;
    var StubDir: string:= Fx.P('stub');
    TDirectory.CreateDirectory(StubDir);
    TFile.WriteAllText(TPath.Combine(StubDir, 'DragLint.Plugin.FixCommand.pas'), Real.Substring(0, Impl) + #13#10 + STUB_BODY.Substring(2), TEncoding.ASCII);
    var OutDir: string:= Fx.P('out');
    var Dcu: string:= Fx.P('dcu');
    TDirectory.CreateDirectory(OutDir);
    TDirectory.CreateDirectory(Dcu);
    var B: TDLProcResult:= TT4e6.GatedBat(Fx.P('bat'), ['cd /d "' + TDLPaths.Repo('tests') + '"',
      'dcc64 -B -Q -E"' + OutDir + '" -N0"' + Dcu + '" -U"' + StubDir + '" FixCommandTests.dpr', 'echo BUILD_EXITCODE=%ERRORLEVEL%']);
    if not B.Both.Contains('BUILD_EXITCODE=0') then
    begin
      Check('positive control: the stub (old behaviour) fails the test (stub build failed: ' + B.Both.Substring(Max(0, Length(B.Both) - 300)) + ')', False);  // dl:ok large-magic-number@08f7 -- test code: size/timeout literal used once in this check, a named constant adds nothing
      Exit;
    end;
    var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(OutDir, 'FixCommandTests.exe'), [], OutDir, 120000);  // dl:ok large-magic-number@040e -- test code: size/timeout literal used once in this check, a named constant adds nothing
    Check('positive control: the stub (old behaviour) fails the test', R.ExitCode <> 0);
  finally
    Fx.Free;
  end;
end;

/// <summary>The runner's section 3: source anchors.</summary>
procedure RunAnchors;
begin
  var Fm: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Cmd.FixMarker.pas'));
  var Sf: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.StructureForm.pas'));
  var Dpk: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\dclDragLintWizard.dpk'));
  Check('FixMarker uses the unit and passes the active project',
    C4Rx(Fm, 'DragLint\.Plugin\.FixCommand') and C4Rx(Fm, 'GetActiveProjectFilePath') and C4Rx(Fm, 'FixBlockedReason\('));
  Check('StructureForm routes the with rules through the project branch',
    C4Rx(Sf, 'FixRuleNeedsProject\(ND\.Code\)') and C4Rx(Sf, 'FixBlockedReason|NOT run'));
  Check('the package contains the unit', C4Rx(Dpk, 'DragLint\.Plugin\.FixCommand in ''DragLint\.Plugin\.FixCommand\.pas'''));
end;

procedure TDLT5cs3PluginFixCommandTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
    RunStubControl;
    RunAnchors;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3PluginFixCommandTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3PluginFixCommandTest.T5cs3PluginFixCommandCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3PluginFixCommandCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3PluginFixCommandTest);

end.
