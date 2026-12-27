unit DLT.V280d5fix28.DprOnly;

/// <summary>A project that has a .dpr and no .dproj (Delphi 5): index, renewal, project rules, usages.</summary>
/// <remarks>Category v280d5fix28. The sample is written into a scratch folder; every run starts in it.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One small Delphi 5 program per test.</summary>
  [TestFixture]
  [Category('v280d5fix28')]
  TDLTV280DprOnlyTest = class
  strict private
    FWork: TC4Fx;
    function Lint(const pProject: string; const pRule: string): string;
  public
    /// <summary>Writes the sample.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`--db _D-RAG\x.sqlite` makes the folder, as `.\_D-RAG\x.sqlite` and a full path do.</summary>
    [Test] procedure IndexMakesTheFolderOfABareRelativePath;
    /// <summary>A verb with an output file makes its folder.</summary>
    /// <param name="pLine">The command, without the output option.</param>
    /// <param name="pOption">The output option.</param>
    [Test]
    [TestCase('lint', 'lint uOrder.pas --json;--output', ';')]
    [TestCase('lint-all', 'lint-all --db x.sqlite;--output', ';')]
    [TestCase('baseline', 'lint-all --db x.sqlite;--write-baseline', ';')]
    [TestCase('graph', 'graph --db x.sqlite --name Total;--output', ';')]
    [TestCase('repair order', 'metrics --repair-order --db x.sqlite;--output', ';')]
    [TestCase('fonts', 'font-report --project Shop.dpr;--output', ';')]
    [TestCase('font plan', 'font-replace --project Shop.dpr --from Arial --to Tahoma;--output', ';')]
    [TestCase('parts list', 'sbom --project Shop.dpr --db x.sqlite;--output', ';')]
    [TestCase('communities', 'communities --db x.sqlite;--output', ';')]
    [TestCase('explorer', 'explorer --db x.sqlite;--output', ';')]
    procedure OutputFolderIsMade(const pLine, pOption: string);
    /// <summary>A chart over a stale index names the command that renews it.</summary>
    [Test] procedure StaleChartNamesTheReindexCommand;
    /// <summary>A renewal without --target-compiler keeps the $IFDEF branches of the first run; the option changes them.</summary>
    [Test] procedure RenewalKeepsTheCompiler;
    /// <summary>A project with a .dproj takes its version from there, whatever the index was built with.</summary>
    [Test] procedure RenewalOfADprojIsNotHeld;
    /// <summary>The units of the .dpr are its members: nothing is missing from a .dproj nobody has.</summary>
    [Test] procedure ListedUnitsAreNotMissing;
    /// <summary>Control: a used unit the .dpr does not list is reported, and the advice names the .dpr alone.</summary>
    [Test] procedure UnlistedUnitIsReported;
    /// <summary>Control: a .dpr with a .dproj beside it is judged with that .dproj.</summary>
    [Test] procedure DprojBesideTheDprIsRead;
    /// <summary>The rules that need a .dproj say so, not that no project was given.</summary>
    [Test] procedure RulesNotRunNameTheDproj;
    /// <summary>`usages` of arguments: call, read, write and 'maybe by reference'.</summary>
    /// <param name="pName">The member.</param>
    /// <param name="pGroup">Its group.</param>
    /// <param name="pAccess">Its access; empty = none shown.</param>
    [Test]
    [TestCase('a function', 'Total,calls,')]
    [TestCase('a property', 'Sum,reads,')]
    [TestCase('a field by value', 'FByValue,reads,')]
    [TestCase('a field of an RTL routine', 'FConverted,reads,')]
    [TestCase('a field by reference', 'FFilled,writes,var')]
    [TestCase('a field the RTL fills', 'FSized,writes,var')]
    [TestCase('a field of an unknown routine', 'FUnknown,reads,maybe by reference')]
    procedure UsageOfAnArgument(const pName, pGroup, pAccess: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Process;

const
  DB = 'x.sqlite';
  GROUPS: TArray<string> = ['reads', 'writes', 'calls', 'types'];

procedure TDLTV280DprOnlyTest.Setup;
begin
  FWork:= TC4Fx.Create('v280dpronly');
  FWork.Put('Shop.dpr', 'program Shop;'#10'uses'#10'  SysUtils,'#10'  uOrder in ''uOrder.pas'','#10'  uShow in ''uShow.pas'';'#10'begin'#10'end.'#10);
  FWork.Put('uOrder.pas', 'unit uOrder;'#10'interface'#10'type'#10'  TOrder = class'#10'  public'#10'    FByValue: Integer;'#10'    FConverted: Currency;'#10 +
    '    FFilled: Integer;'#10'    FSized: string;'#10'    FUnknown: Integer;'#10'    function Total: Currency;'#10'    property Sum: Integer read FByValue;'#10 +
    '  end;'#10'procedure Show(Value: Integer);'#10'procedure Fill(var Value: Integer);'#10'implementation'#10 +
    'function TOrder.Total: Currency;'#10'begin'#10'  Result := 1;'#10'end;'#10'procedure Show(Value: Integer);'#10'begin'#10'end;'#10 +
    'procedure Fill(var Value: Integer);'#10'begin'#10'  Value := 1;'#10'end;'#10'end.'#10);
  FWork.Put('uShow.pas', 'unit uShow;'#10'interface'#10'uses uOrder;'#10'procedure Print(Order: TOrder);'#10'implementation'#10'uses SysUtils, Elsewhere;'#10 +
    '{$IFDEF VER130}'#10'procedure OnlyInDelphi5;'#10'begin'#10'end;'#10'{$ENDIF}'#10 +
    'procedure Print(Order: TOrder);'#10'begin'#10'  WriteLn(CurrToStr(Order.Total));'#10'  Mystery(Order.Total);'#10'  Mystery(Order.Sum);'#10'  Show(Order.FByValue);'#10 +
    '  WriteLn(CurrToStr(Order.FConverted));'#10'  Fill(Order.FFilled);'#10'  SetLength(Order.FSized, 3);'#10'  Mystery(Order.FUnknown);'#10'end;'#10'end.'#10);
  FWork.Run(['index', '--project', 'Shop.dpr', '--db', FWork.Db.Replace('fx.sqlite', DB), '--target-compiler', '5']);
end;

procedure TDLTV280DprOnlyTest.TearDown;
begin
  FWork.Free;
end;

procedure TDLTV280DprOnlyTest.IndexMakesTheFolderOfABareRelativePath;
begin
  for var Path: string in ['_D-RAG\a.sqlite', '.\second\a.sqlite', 'deep\er\a.sqlite', FWork.P('full\a.sqlite')] do
  begin
    var Run: TC4Res:= FWork.Run(['index', '--project', 'Shop.dpr', '--db', Path]);
    Assert.AreEqual(0, Run.Code, Path + ': ' + Run.Out);
    Assert.IsTrue(TFile.Exists(TPath.Combine(FWork.Work, Path)), Path);
  end;
end;

procedure TDLTV280DprOnlyTest.OutputFolderIsMade(const pLine, pOption: string);
begin
  { always the engine program: one of these commands starts itself again, and with --output the screen stays empty }
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pLine.Split([' ']) + [pOption, 'reports\new\out.txt'], FWork.Work);
  Assert.IsTrue(TFile.Exists(FWork.P('reports\new\out.txt')), Run.Both);
  Assert.IsFalse(Run.Both.Contains('FATAL'), Run.Both);
end;

procedure TDLTV280DprOnlyTest.StaleChartNamesTheReindexCommand;
begin
  FWork.Run(['index', '--project', 'Shop.dpr', '--db', '.\_D-RAG\Shop.sqlite', '--target-compiler', '5']);
  FWork.Put('uShow.pas', FWork.Text('uShow.pas') + #10);
  var Run: TC4Res:= FWork.Run(['ask', 'who-calls', '--target', 'uOrder.TOrder.Total', '--db', FWork.P('_D-RAG\Shop.sqlite')]);
  Assert.Contains(Run.Out, 'stale index');
  Assert.Contains(Run.Out, Format('index --project ''%s'' --db ''%s''', [FWork.P('Shop.dpr'), FWork.P('_D-RAG\Shop.sqlite')]));
end;

procedure TDLTV280DprOnlyTest.RenewalKeepsTheCompiler;

  function HasBranch: Boolean;
  begin
    Result:= FWork.Run(['query', '--name', 'OnlyInDelphi5', '--db', DB]).Out.Contains('uShow.pas');
  end;

begin
  Assert.IsTrue(HasBranch, 'control: the first run took the branch');
  FWork.Put('uShow.pas', FWork.Text('uShow.pas') + #10);
  var Run: TC4Res:= FWork.Run(['index', '--project', 'Shop.dpr', '--db', DB]);
  Assert.IsTrue(HasBranch, Run.Out);
  Assert.Contains(Run.Out, 'target compiler: Delphi 5');
  FWork.Run(['index', '--project', 'Shop.dpr', '--db', DB, '--target-compiler', '13']);
  Assert.IsFalse(HasBranch, 'the option wins');
end;

procedure TDLTV280DprOnlyTest.RenewalOfADprojIsNotHeld;
begin
  FWork.Put('Shop.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Shop.dpr</MainSource>' +
    '<ProjectVersion>20.3</ProjectVersion></PropertyGroup></Project>'#10);
  var Run: TC4Res:= FWork.Run(['index', '--project', 'Shop.dpr', '--db', DB]);
  Assert.IsFalse(Run.Out.Contains('target compiler: Delphi 5'), Run.Out);
end;

function TDLTV280DprOnlyTest.Lint(const pProject, pRule: string): string;
begin
  Result:= FWork.Run(['lint-all', '--db', DB, '--project', pProject, '--rule', pRule]).Out;
end;

procedure TDLTV280DprOnlyTest.ListedUnitsAreNotMissing;
begin
  Assert.IsFalse(Lint('Shop.dpr', 'unit-not-in-dpr').Contains('missing from'), Lint('Shop.dpr', 'unit-not-in-dpr'));
end;

procedure TDLTV280DprOnlyTest.UnlistedUnitIsReported;
begin
  FWork.Put('Shop.dpr', 'program Shop;'#10'uses'#10'  uShow in ''uShow.pas'';'#10'begin'#10'end.'#10);
  FWork.Run(['index', '--project', 'Shop.dpr', '--db', DB]);
  var Found: string:= Lint('Shop.dpr', 'unit-not-in-dpr');
  Assert.Contains(Found, 'Unit "uOrder" is in the compile closure but not in the uses clause of Shop.dpr');
  Assert.IsFalse(Found.Contains('.dproj'), Found);
end;

procedure TDLTV280DprOnlyTest.DprojBesideTheDprIsRead;
begin
  FWork.Put('Shop.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Shop.dpr</MainSource>' +
    '</PropertyGroup><ItemGroup><DCCReference Include="uOrder.pas"/></ItemGroup></Project>'#10);
  var Found: string:= Lint('Shop.dpr', 'unit-not-in-dpr');
  Assert.Contains(Found, 'Unit "uShow" is in Shop.dpr uses clause but missing from .dproj');
  Assert.IsFalse(Found.Contains('"uOrder"'), Found);
end;

procedure TDLTV280DprOnlyTest.RulesNotRunNameTheDproj;
begin
  var Found: string:= Lint('Shop.dpr', 'ifdef-undefined-symbol');
  Assert.Contains(Found, 'Shop.dpr has no .dproj beside it');
  Assert.IsFalse(Found.Contains('no project resolves'), Found);
end;

procedure TDLTV280DprOnlyTest.UsageOfAnArgument(const pName, pGroup, pAccess: string);
begin
  var Text: string:= FWork.Run(['usages', '--name', 'TOrder.' + pName, '--db', DB, '--json']).Out;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Copy(Text, Pos('{', Text), MaxInt));
  try
    Assert.IsNotNull(Root, Text);
    for var Group: string in GROUPS do
      for var Row: TJSONValue in Root.GetValue<TJSONArray>(Group) do
      begin
        if not Row.GetValue<string>('file').EndsWith('uShow.pas') then Continue;
        Assert.AreEqual(pGroup, Group, Text);
        Assert.AreEqual(pAccess, Row.GetValue<string>('access', ''), Text);
      end;
    Assert.IsTrue(Text.Contains('uShow.pas'), 'control: the argument was found: ' + Text);
  finally
    Root.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280DprOnlyTest);

end.