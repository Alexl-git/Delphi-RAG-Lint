unit DLT.T2h1.TestProjectRuleScoping;

/// <summary>Two rules that fired on shapes no caller could fix: method-pascalcase is silent on DUnitX [Test] / [TestCase(...)] / [Setup] methods (scoped by the attribute, not by the project) while an unattributed badly named method in the same class is still reported, and unsafe-shellexecute turns on the SHELL not the literal: CreateProcess with a non-nil lpApplicationName is silent, exactly one finding remains (the cmd.exe form with a nil lpApplicationName) and its message names the command interpreter and the lpApplicationName remedy.</summary>
/// <remarks>Twin of tests\autotest\run_test_project_rule_scoping.ps1 (9 tests, same expectations). Each section carries its own positive control so neither can pass vacuously. The reports are filtered to the rule under test (a whole-report grep broke when other rules began quoting the same names). Engine runs are in-process. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_test_project_rule_scoping.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TestProjectRuleScopingTest = class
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
    procedure H1TestProjectRuleScopingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

function Lns(const pL: array of string): string;
begin
  Result:= '';
  for var L: string in pL do
    Result:= Result + L + #10;
end;

function RuleLines(const pReport, pRule: string): string;
begin
  Result:= '';
  for var L: string in pReport.Split([#10]) do
    if L.Contains(pRule) then
      Result:= Result + L + #10;
end;

procedure TDLT2h1TestProjectRuleScopingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hscoping');
  try
    Fx.Put('uTestsFixture.pas', Lns(['unit uTestsFixture;', 'interface', 'uses DUnitX.TestFramework;', 'type', '  [TestFixture]', '  TMyTests = class', '  public',
      '    [Test]', '    procedure Widget_does_the_thing;', '    [Test]', '    [TestCase(''a'',''1,2'')]', '    procedure Other_case_here;', '    [Setup]',
      '    procedure Before_each_one;', '    procedure plain_helper_bad_name;', '    procedure PlainHelper;', '  end;', 'implementation',
      'procedure TMyTests.Widget_does_the_thing; begin end;', 'procedure TMyTests.Other_case_here; begin end;',
      'procedure TMyTests.Before_each_one; begin end;', 'procedure TMyTests.plain_helper_bad_name; begin end;', 'procedure TMyTests.PlainHelper; begin end;', 'end.']));
    Fx.Put('uProcLaunch.pas', Lns(['unit uProcLaunch;', 'interface', 'uses Winapi.Windows, System.SysUtils;', 'procedure ViaShell(const ACommandLine: string);',
      'procedure ViaAppName(const AArgs: string);', 'implementation', '', 'procedure ViaShell(const ACommandLine: string);',
      'var LCmd: string; LStart: TStartupInfo; LProc: TProcessInformation;', 'begin', '  LCmd:= ''cmd.exe /c '' + ACommandLine + '' >nul 2>&1'';', '  UniqueString(LCmd);',
      '  if not CreateProcess(nil, PChar(LCmd), nil, nil, False, 0, nil, nil, LStart, LProc) then Exit;', 'end;', '',
      'procedure ViaAppName(const AArgs: string);',
      'var LCmd: string; LExe: string; LStart: TStartupInfo; LProc: TProcessInformation;', 'begin', '  LExe:= ''C:\Windows\System32\icacls.exe'';',
      '  LCmd:= ''icacls '' + AArgs;', '  UniqueString(LCmd);',
      '  if not CreateProcess(PChar(LExe), PChar(LCmd), nil, nil, False, 0, nil, nil, LStart, LProc) then Exit;', 'end;', '', 'end.']));
    var Naming: string:= RuleLines(Fx.Run(['lint', Fx.P('uTestsFixture.pas')]).Out, 'method-pascalcase');
    var Proc: string:= RuleLines(Fx.Run(['lint', Fx.P('uProcLaunch.pas')]).Out, 'unsafe-shellexecute');
    FRec.Add('s1_bare_test', not Naming.Contains('Widget_does_the_thing'), 'a bare [Test] method is reported: ' + Naming);
    FRec.Add('s1_testcase', not Naming.Contains('Other_case_here'), 'a [TestCase(...)] method is reported (only bare identifier attributes matched): ' + Naming);
    FRec.Add('s1_setup', not Naming.Contains('Before_each_one'), 'a [Setup] method is reported: ' + Naming);
    FRec.Add('s1_control_unattributed', Naming.Contains('plain_helper_bad_name'), 'the unattributed badly named method is not reported (the exemption disabled the rule): ' + Naming);
    FRec.Add('s1_control_rule', Naming.Contains('method-pascalcase'), 'the report does not name method-pascalcase: ' + Naming);
    FRec.Add('s2_nonnil_silent', not C4Rx(Proc, 'icacls\.exe|ViaAppName'), 'CreateProcess with a non-nil lpApplicationName is reported: ' + Proc);
    var Hits: Integer:= C4Occ(Proc, 'unsafe-shellexecute');
    FRec.Add('s2_one_finding', Hits = 1, 'unsafe-shellexecute findings: ' + IntToStr(Hits) + ', expected exactly 1');
    FRec.Add('s2_control_fires', Proc.Contains('unsafe-shellexecute'), 'the cmd.exe form with a nil lpApplicationName is not reported (the fix silenced the rule)');
    FRec.Add('s2_control_message', Proc.Contains('command interpreter') and Proc.Contains('lpApplicationName'), 'the message lacks the interpreter / lpApplicationName remedy: ' + Proc);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1TestProjectRuleScopingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TestProjectRuleScopingTest.H1TestProjectRuleScopingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TestProjectRuleScopingCheck', ['s1_bare_test', 's1_testcase', 's1_setup', 's1_control_unattributed', 's1_control_rule', 's2_nonnil_silent', 's2_one_finding', 's2_control_fires', 's2_control_message']);
  TDUnitX.RegisterTestFixture(TDLT2h1TestProjectRuleScopingTest);

end.
