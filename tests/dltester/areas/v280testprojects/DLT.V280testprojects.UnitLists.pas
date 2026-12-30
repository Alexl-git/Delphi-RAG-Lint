unit DLT.V280testprojects.UnitLists;

/// <summary>Guard: every program and package of the repository lists every repository unit it reaches through uses.</summary>
/// <remarks>The rule and the closure are in DLT.UnitLists, which also writes the entries: tests\battery.bat unit-lists --apply.
/// Text only, nothing is compiled. Category v280testprojects.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The unit-list guard.</summary>
  [TestFixture]
  [Category('v280testprojects')]
  TDLTV280UnitLists = class
  public
    /// <summary>The discovery sees the programs; a filter that matched nothing would make the other tests empty.</summary>
    [Test] procedure DiscoveryFindsThePrograms;
    /// <summary>No program reaches a repository unit that it does not list, apart from the listed exceptions.</summary>
    [Test] procedure EveryReachedUnitIsListed;
    /// <summary>Every exception line has a reason and still excuses something.</summary>
    [Test] procedure EveryExceptionIsStillNeeded;
    /// <summary>Negative control: a planted unit missing from the .dpr and one missing from the .dproj are reported.</summary>
    [Test] procedure APlantedMissingUnitIsReported;
    /// <summary>A demo's own unit in a folder below it (generated, .PAS) wins over a unit of the same name in the tests.</summary>
    [Test] procedure ADemoUsesItsOwnUnits;
    /// <summary>The generator of "DLBattery.exe unit-lists --apply" lists the planted units in both files, and a second run writes nothing.</summary>
    [Test] procedure TheGeneratorListsThemOnce;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.UnitLists,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  MIN_PROGRAMS = 100;

function Tracked: TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= TDLProcess.Run('git.exe', ['-C', TDLPaths.RepoRoot, 'ls-files', DL_UNITS_SPECS[0], DL_UNITS_SPECS[1], DL_UNITS_SPECS[2]], '');
  Assert.AreEqual(0, R.ExitCode, 'git ls-files: ' + R.Both);
  for var Line: string in R.StdOut.Split([#10]) do
    if Line.Trim <> '' then Result:= Result + [Line.Trim];
end;

function Line(const pFinding: TULFinding): string;
begin
  Result:= pFinding.&Program + #9 + pFinding.Where + #9 + pFinding.UnitFile;
end;

procedure TDLTV280UnitLists.DiscoveryFindsThePrograms;
begin
  var Programs: Integer;
  TDLUnitLists.Findings(TDLPaths.RepoRoot, Tracked, Programs);
  Assert.IsTrue(Programs >= MIN_PROGRAMS, Format('only %d programs found', [Programs]));
end;

procedure TDLTV280UnitLists.EveryReachedUnitIsListed;
begin
  var Bad: TStringList:= TStringList.Create;
  try
    for var F: TULFinding in TDLUnitLists.Open(TDLPaths.RepoRoot, Tracked) do Bad.Add(Line(F));
    // the whole list goes to a file: an assert message is cut in the logs
    var Report: string:= GetEnvironmentVariable('DLTESTER_UNITLISTS_REPORT');
    if Report <> '' then Bad.SaveToFile(Report, TEncoding.ASCII);
    Assert.IsTrue(Bad.Count = 0, Format('%d units used but not listed. Run tests\battery.bat unit-lists --apply (writes the entries), or add a line to %s with a reason:', [Bad.Count, DL_UNITS_ALLOW]) +
      sLineBreak + Bad.Text);
  finally
    Bad.Free;
  end;
end;

procedure TDLTV280UnitLists.EveryExceptionIsStillNeeded;
begin
  var Programs: Integer;
  var All: TArray<TULFinding>:= TDLUnitLists.Findings(TDLPaths.RepoRoot, Tracked, Programs);
  var Bad: TArray<string>:= nil;
  for var A: TULAllow in TDLUnitLists.Allowed(TDLPaths.RepoRoot) do
  begin
    var Used: Boolean:= False;
    for var F: TULFinding in All do Used:= Used or TDLUnitLists.Excuses(A, F);
    if not Used then Bad:= Bad + [A.&Program + ' ' + A.Pattern + ': excuses nothing, remove the line'];
    if A.Reason = '' then Bad:= Bad + [A.&Program + ' ' + A.Pattern + ': no reason'];
  end;
  Assert.IsTrue(Length(Bad) = 0, DL_UNITS_ALLOW + ' is out of date: ' + string.Join(sLineBreak, Bad));
end;

procedure TDLTV280UnitLists.APlantedMissingUnitIsReported;
begin
  var Dir: string:= TDLTemp.NewTestDir('v280testprojects', 'unitlists');
  var Put: TProc<string, string>:= procedure(pName, pText: string)
    begin
      TFile.WriteAllText(TPath.Combine(Dir, pName), pText, TEncoding.ASCII);
    end;
  Put('Plant.dpr', 'program Plant; uses System.SysUtils, // NotAUnit,'#13#10'  uA in ''uA.pas'', {$I more.inc} uC; begin end.');
  Put('Plant.dproj', '<Project><ItemGroup><DCCReference Include="uA.pas"/><DCCReference Include="uInc.pas"/></ItemGroup></Project>');
  Put('more.inc', 'uInc in ''uInc.pas'',');
  Put('uA.pas', 'unit uA; interface implementation uses uB; const S = ''uses uStr;''; end.');
  Put('uB.pas', 'unit uB; interface implementation end.');
  Put('uC.pas', 'unit uC; interface implementation end.');
  Put('uInc.pas', 'unit uInc; interface implementation end.');
  Put('uStr.pas', 'unit uStr; interface implementation end.');
  var Got: string:= '';
  for var F: TULFinding in TDLUnitLists.Missing(Dir, ['uA.pas', 'uB.pas', 'uC.pas', 'uInc.pas', 'uStr.pas'], 'Plant.dpr') do Got:= Got + F.Where + ':' + F.UnitFile + ' ';
  // uB: used by uA, listed nowhere. uC: in the .dpr only.
  Assert.AreEqual('dproj:uC.pas dpr:uB.pas dproj:uB.pas', Got.Trim);
end;

procedure TDLTV280UnitLists.ADemoUsesItsOwnUnits;
begin
  var Dir: string:= TDLTemp.NewTestDir('v280testprojects', 'unitlists-demo');
  var Put: TProc<string, string>:= procedure(pName, pText: string)
    begin
      var Full: string:= TPath.Combine(Dir, pName);
      TDirectory.CreateDirectory(ExtractFileDir(Full));
      TFile.WriteAllText(Full, pText, TEncoding.ASCII);
    end;
  Put('demos\shop\Shop.dpr', 'program Shop; uses uRow in ''shared\uRow.PAS''; begin end.');
  Put('demos\shop\shared\uRow.PAS', 'unit uRow; interface implementation end.');
  Put('tests\gen\uRow.pas', 'unit uRow; interface implementation uses uOnlyInTests; end.');
  Put('tests\gen\uOnlyInTests.pas', 'unit uOnlyInTests; interface implementation end.');
  var Files: TArray<string>:= ['demos/shop/shared/uRow.PAS', 'tests/gen/uOnlyInTests.pas', 'tests/gen/uRow.pas'];
  Assert.AreEqual(0, Integer(Length(TDLUnitLists.Missing(Dir, Files, 'demos/shop/Shop.dpr'))), 'the copy in the tests was followed');
end;

procedure TDLTV280UnitLists.TheGeneratorListsThemOnce;
begin
  var Dir: string:= TDLTemp.NewTestDir('v280testprojects', 'unitlists-apply');
  var Put: TProc<string, string>:= procedure(pName, pText: string)
    begin
      TFile.WriteAllText(TPath.Combine(Dir, pName), pText, TEncoding.ASCII);
    end;
  Put('Plant.dpr', 'program Plant;'#13#10'uses'#13#10'  uA in ''uA.pas'' // why'#13#10'  ;'#13#10'begin'#13#10'end.'#13#10);
  Put('Plant.dproj', '<Project>'#13#10'    <DCCReference Include="uA.pas"/>'#13#10'</Project>'#13#10);
  Put('uA.pas', 'unit uA; interface implementation uses uB; end.');
  Put('uB.pas', 'unit uB; interface implementation end.');
  var Files: TArray<string>:= ['Plant.dpr', 'uA.pas', 'uB.pas'];
  var Failed: TArray<string>;
  Assert.AreEqual(2, TDLUnitLists.Apply(Dir, Files, Failed), 'one entry per list');
  Assert.AreEqual(0, Integer(Length(Failed)), string.Join(sLineBreak, Failed));
  Assert.AreEqual(0, Integer(Length(TDLUnitLists.Open(Dir, Files))), 'nothing left');
  Assert.AreEqual(0, TDLUnitLists.Apply(Dir, Files, Failed), 'second run');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Dir, 'Plant.dpr')), '  ,'#13#10'  uB in ''uB.pas'';'#13#10'begin');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Dir, 'Plant.dproj')), '<DCCReference Include="uA.pas"/>'#13#10'    <DCCReference Include="uB.pas"/>');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280UnitLists);

end.
