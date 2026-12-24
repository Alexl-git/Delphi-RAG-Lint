unit DLT.V250app2regex25.BigNames;

/// <summary>2.5 APP2REGEX25: ui-call-in-console-or-service (v152 APP2) joined every dialog-showing routine name of the
/// program's closure into ONE alternation regex. On a project with thousands of such routines the pattern passed PCRE's
/// 64 KB limit (ERegularExpressionError "regular expression is too large at offset 65287", DLTester1) and lint-all
/// printed "CheckProject skipped" -- no finding of the project phase was reported. The names are now found by an
/// identifier scan and a set lookup; findings are the same as before.</summary>
/// <remarks>Category v250app2regex25. Every case writes its fixture into its own folder and removes it. Notes:
/// C:\TEMP\claude\lanes\v250\APP2REGEX25\NOTES.md.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A console program calling dialog routines of a unit with few and with very many routines.</summary>
  [TestFixture]
  [Category('v250app2regex25')]
  TDLV250App2Regex25Test = class
  public
    /// <summary>Control (GREEN before and after): 3 dialog routines; lint-all reports the plain and the qualified calls
    /// and not a call whose qualifier names another unit.</summary>
    [Test] procedure SmallProjectFindingsUnchanged;
    /// <summary>RED before the fix: 4000 dialog routines (pattern well over 64 KB); lint-all must not print "skipped" and
    /// must report the planted calls, plain and qualified.</summary>
    [Test] procedure HugeProjectStillReports;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;

const
  RULE_ID = 'ui-call-in-console-or-service';
  LINE_PLAIN = 6;      { AskDialogRoutine0003; }
  LINE_QUALIFIED = 7;  { UAsk.AskDialogRoutine0002; }
  LINE_PLAIN2 = 8;     { AskDialogRoutine0001; }
  LINE_WRONGQ = 9;     { Other.AskDialogRoutine0001; -- qualifier names another unit, not reported }

function UnitText(pCount: Integer): string;
begin
  var LB: TStringBuilder:= TStringBuilder.Create;
  try
    LB.Append('unit UAsk;'#13#10'interface'#13#10);
    for var I: Integer:= 1 to pCount do LB.Append('procedure AskDialogRoutine' + Format('%.4d', [I]) + ';'#13#10);
    LB.Append('implementation'#13#10'uses Vcl.Dialogs;'#13#10);
    for var I: Integer:= 1 to pCount do
      LB.Append('procedure AskDialogRoutine' + Format('%.4d', [I]) + ';'#13#10'begin'#13#10'  ShowMessage(''x'');'#13#10'end;'#13#10);
    LB.Append('end.'#13#10);
    Result:= LB.ToString;
  finally
    LB.Free;
  end;
end;

function ProgramText: string;
begin
  Result:= 'program App;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  UAsk in ''UAsk.pas'';'#13#10'begin'#13#10 +
    '  AskDialogRoutine0003;'#13#10 + '  UAsk.AskDialogRoutine0002;'#13#10 + '  AskDialogRoutine0001;'#13#10 +
    '  Other.AskDialogRoutine0001;'#13#10'end.'#13#10;
end;

function DprojText: string;
begin
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <ProjectGuid>{5E1B6C1B-2500-4C0E-9A55-0123456789AC}</ProjectGuid>'#13#10 +
    '    <MainSource>App.dpr</MainSource>'#13#10'    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win64</Platform>'#13#10'    <TargetedPlatforms>3</TargetedPlatforms>'#13#10 +
    '    <AppType>Application</AppType>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10'    <DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="UAsk.pas"/>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10;
end;

/// <summary>True when pOut holds a row of RULE_ID at App.dpr line pLine.</summary>
function Has(const pOut: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var LLine: string in pOut.Split([#10]) do
    if LLine.Contains('App.dpr:' + IntToStr(pLine) + ':') and LLine.Contains(' ' + RULE_ID + ':') then Exit(True);
end;

/// <summary>Writes the project, indexes it and returns the lint-all output of RULE_ID.</summary>
function LintAll(const pDir: string; pCount: Integer): string;
begin
  TFile.WriteAllText(TPath.Combine(pDir, 'UAsk.pas'), UnitText(pCount), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pDir, 'App.dpr'), ProgramText, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pDir, 'App.dproj'), DprojText, TEncoding.ASCII);
  var LDb: string:= TPath.Combine(pDir, 'App.sqlite');
  var LIdx: string:= TDLEngine.Run(['index', '--project', TPath.Combine(pDir, 'App.dproj'), '--db', LDb], pDir).Both;
  Assert.IsTrue(TFile.Exists(LDb), 'index built: ' + LIdx);
  Result:= TDLEngine.Run(['lint-all', '--db', LDb, '--enable', RULE_ID, '--no-reindex'], pDir).Both;
end;

procedure Check(const pOut: string);
begin
  Assert.IsFalse(pOut.Contains('CheckProject skipped'), 'the project check must not be skipped: ' + Copy(pOut, 1, 600));
  Assert.IsTrue(Has(pOut, LINE_PLAIN), 'plain call reported: ' + Copy(pOut, 1, 600));
  Assert.IsTrue(Has(pOut, LINE_QUALIFIED), 'qualified call reported: ' + Copy(pOut, 1, 600));
  Assert.IsTrue(Has(pOut, LINE_PLAIN2), 'second plain call reported: ' + Copy(pOut, 1, 600));
  Assert.IsFalse(Has(pOut, LINE_WRONGQ), 'a qualifier naming another unit is not reported: ' + Copy(pOut, 1, 600));
end;

procedure TDLV250App2Regex25Test.SmallProjectFindingsUnchanged;
begin
  var LDir: string:= TDLWorkDir.New('v250app2regex25');
  try
    Check(LintAll(LDir, 3));
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV250App2Regex25Test.HugeProjectStillReports;
begin
  var LDir: string:= TDLWorkDir.New('v250app2regex25');
  try
    Check(LintAll(LDir, 4000));
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250App2Regex25Test);

end.
