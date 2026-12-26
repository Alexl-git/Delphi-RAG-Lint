unit DLT.V290w36.Cycles;

/// <summary>2.9 W3-6: cycles --unit narrows the list, --causes, --plan and the graph to one group; the new leaf unit gets
/// only the uses its text needs; cycles --fix names the other projects that need the new unit.</summary>
/// <remarks>Category v290w36. Nothing is compiled: --no-compile.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util,
  DLT.Engine;

type
  [TestFixture]
  [Category('v290w36')]
  TDLV290w36CyclesTest = class
  strict private
    FW: TD4Fx;
    function Cycles(const pMore: TArray<string>): TDLRunResult;
  public
    /// <summary>One program with two groups: uCommon with uB, uM with uN; a second program lists uCommon.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The plain list, --causes, --plan and the graph of --unit uM hold its group and not the other one.</summary>
    [Test]
    [TestCase('list', '')]
    [TestCase('causes', '--causes')]
    [TestCase('plan', '--plan')]
    [TestCase('graph', '--format,dot')]
    [TestCase('json', '--causes,--format,json')]
    procedure UnitKeepsOnlyItsGroup(const pFirst: string; const pSecond: string = ''; const pThird: string = '');
    /// <summary>Without --unit both groups are there, as before.</summary>
    [Test]
    procedure WithoutUnitBothGroups;
    /// <summary>A unit in no group: exit 0, an empty JSON list, the note on stderr.</summary>
    [Test]
    procedure UnitInNoGroupIsEmpty;
    /// <summary>The leaf that takes a record of Integer and string does not name uSpare, which the index knows and the record does not need.</summary>
    [Test]
    procedure LeafTakesOnlyNeededUses;
    /// <summary>A moved type that does use a uSpare name keeps uSpare in the leaf.</summary>
    [Test]
    procedure LeafKeepsTheUsedEntry;
    /// <summary>The dry run of --fix names the second program and the unit it shares.</summary>
    [Test]
    procedure FixNamesTheOtherProject;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.WorkDir;

function LeafText(const pPlan: string): string;
begin
  var At: Integer:= pPlan.IndexOf('unit uCommon.Untangle;');
  if At < 0 then Exit('');
  Result:= pPlan.Substring(At, pPlan.IndexOf('implementation', At) - At);
end;

function TDLV290w36CyclesTest.Cycles(const pMore: TArray<string>): TDLRunResult;
begin
  var Args: TArray<string>:= ['cycles', '--db', FW.Db, '--library-db', 'none'];
  Result:= TDLEngine.Run(Args + pMore, FW.Dir);
end;

procedure TDLV290w36CyclesTest.SetupFixture;
begin
  FW:= TD4.NewFx('w36cyc');
  TDirectory.CreateDirectory(TPath.Combine(FW.Dir, '.git'));
  TD4.Put(FW, 'App.dpr', ['program App;', '{$APPTYPE CONSOLE}', 'uses', '  uCommon in ''uCommon.pas'',', '  uB in ''uB.pas'',',
    '  uSpare in ''uSpare.pas'',', '  uM in ''uM.pas'',', '  uN in ''uN.pas'';', 'begin', '  Log(''a'');', 'end.']);
  TD4.Put(FW, 'Second.dpr', ['program Second;', 'uses', '  uCommon in ''uCommon.pas'',', '  uB in ''uB.pas'',', '  uSpare in ''uSpare.pas'';', 'begin', 'end.']);
  TD4.Put(FW, 'Third.dpr', ['program Third;', 'uses', '  uSpare in ''uSpare.pas'';', 'begin', 'end.']);
  TD4.Put(FW, 'uSpare.pas', ['unit uSpare;', 'interface', 'type', '  TSpareKind = (skOne, skTwo);', 'function TrivialText: string;', 'implementation',
    'function TrivialText: string;', 'begin', '  Result:= ''t'';', 'end;', 'end.']);
  TD4.Put(FW, 'uCommon.pas', ['unit uCommon;', 'interface', 'uses System.SysUtils, uSpare, uB;', 'type', '  TItem = record', '    Id: Integer;',
    '    Name: string;', '  end;', '  THolder = class', '    FB: TB;', '    function Name: string;', '  end;', 'procedure Log(const pText: string);',
    'implementation', 'procedure Log(const pText: string);', 'begin', '  Writeln(pText + TrivialText);', 'end;', 'function THolder.Name: string;', 'begin',
    '  Result:= FB.ClassName;', 'end;', 'end.']);
  TD4.Put(FW, 'uB.pas', ['unit uB;', 'interface', 'uses uCommon;', 'type', '  TB = class', '    FItem: TItem;', '  end;', 'implementation', 'end.']);
  TD4.Put(FW, 'uM.pas', ['unit uM;', 'interface', 'uses uN;', 'type', '  TM = class', '    FN: TN;', '  end;', 'implementation', 'end.']);
  TD4.Put(FW, 'uN.pas', ['unit uN;', 'interface', 'type', '  TN = class', '    procedure Go;', '  end;', 'implementation', 'uses uM;',
    'procedure TN.Go;', 'begin', '  TM.Create.Free;', 'end;', 'end.']);
  TD4.IndexProject(FW, 'App.dpr');
end;

procedure TDLV290w36CyclesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV290w36CyclesTest.UnitKeepsOnlyItsGroup(const pFirst, pSecond, pThird: string);
begin
  var More: TArray<string>:= ['--unit', 'uM'];
  for var Arg: string in [pFirst, pSecond, pThird] do
    if Arg <> '' then More:= More + [Arg];
  var Run: TDLRunResult:= Cycles(More);
  Assert.AreEqual(0, Run.ExitCode, Run.StdErr);
  Assert.Contains(Run.StdOut, 'uM');
  { the plan ends with the output cycles will give afterwards, and that lists what is left of every group }
  Assert.DoesNotContain(if pFirst = '--plan' then Run.StdOut.Substring(0, Run.StdOut.LastIndexOf('circular unit group')) else Run.StdOut, 'uCommon');
end;

procedure TDLV290w36CyclesTest.WithoutUnitBothGroups;
begin
  var Run: TDLRunResult:= Cycles([]);
  Assert.AreEqual(0, Run.ExitCode, Run.StdErr);
  Assert.Contains(Run.StdOut, 'uM');
  Assert.Contains(Run.StdOut, 'uCommon');
end;

procedure TDLV290w36CyclesTest.UnitInNoGroupIsEmpty;
begin
  var Run: TDLRunResult:= Cycles(['--unit', 'uSpare', '--format', 'json']);
  Assert.AreEqual(0, Run.ExitCode, Run.StdErr);
  Assert.AreEqual('[]', Run.StdOut.Trim);
  Assert.Contains(Run.StdErr, 'uSpare');
end;

procedure TDLV290w36CyclesTest.LeafTakesOnlyNeededUses;
begin
  var Run: TDLRunResult:= Cycles(['--plan', '--unit', 'uB', '--no-hub-surface']);
  var Leaf: string:= LeafText(Run.StdOut);
  Assert.Contains(Leaf, 'TItem', Run.StdOut);
  Assert.DoesNotContain(Leaf, 'uSpare', Leaf);
end;

procedure TDLV290w36CyclesTest.LeafKeepsTheUsedEntry;
begin
  var Fx: TD4Fx:= TD4.NewFx('w36leaf');
  try
    TD4.Put(Fx, 'App.dpr', ['program App;', 'uses', '  uCommon in ''uCommon.pas'',', '  uB in ''uB.pas'',', '  uSpare in ''uSpare.pas'';', 'begin', 'end.']);
    TD4.Put(Fx, 'uSpare.pas', ['unit uSpare;', 'interface', 'type', '  TSpareKind = (skOne, skTwo);', 'implementation', 'end.']);
    TD4.Put(Fx, 'uCommon.pas', ['unit uCommon;', 'interface', 'uses uSpare, uB;', 'type', '  TItem = record', '    Kind: TSpareKind;', '  end;',
      '  THolder = class', '    FB: TB;', '    procedure Go;', '  end;', 'implementation', 'procedure THolder.Go;', 'begin', '  FB.Free;', 'end;', 'end.']);
    TD4.Put(Fx, 'uB.pas', ['unit uB;', 'interface', 'uses uCommon;', 'type', '  TB = class', '    FItem: TItem;', '  end;', 'implementation', 'end.']);
    TD4.IndexProject(Fx, 'App.dpr');
    var Run: TDLRunResult:= TDLEngine.Run(['cycles', '--db', Fx.Db, '--plan', '--no-hub-surface', '--library-db', 'none'], Fx.Dir);
    Assert.Contains(LeafText(Run.StdOut), 'uSpare', Run.StdOut);
  finally
    TDLWorkDir.Drop(Fx.Work);
  end;
end;

procedure TDLV290w36CyclesTest.FixNamesTheOtherProject;
begin
  var Fix: TArray<string>:= ['--fix', '--project', TPath.Combine(FW.Dir, 'App.dpr'), '--unit', 'uB', '--no-hub-surface', '--no-compile'];
  var Text: TDLRunResult:= Cycles(Fix);
  Assert.AreEqual(0, Text.ExitCode, Text.StdOut + Text.StdErr);
  Assert.Contains(Text.StdOut, 'Second.dpr');
  Assert.DoesNotContain(Text.StdOut, 'Third.dpr');
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Cycles(Fix + ['--format', 'json']).StdOut.Trim);
  try
    Assert.IsTrue(Doc is TJSONObject, 'no document');
    var Others: TJSONArray:= TJSONObject(Doc).GetValue<TJSONArray>('cycles[0].other_projects', nil);
    Assert.IsTrue((Others <> nil) and (Others.Count = 1), Doc.ToJSON);
    Assert.Contains(Others.Items[0].GetValue<string>('project', ''), 'Second.dpr');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290w36CyclesTest);

end.
