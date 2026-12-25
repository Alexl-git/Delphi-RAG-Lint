unit DLT.V270idefix27.AskTargets;

/// <summary>What `drag-lint ask` does with a target that is no full qualified name (IDEFIX27, 2.7).</summary>
/// <remarks>2.6.0: "Solo is not in this index" for a routine that `query --name Solo` finds, and butterfly drew the first of two
/// routines named Save without a word. The engine runs on an index of a small project made here; the plugin's reading of the
/// refusal is tested on the engine's own text. Category v270idefix27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Bare, partly qualified, ambiguous and unknown targets, question by question.</summary>
  [TestFixture]
  [Category('v270idefix27')]
  TDLV270Idefix27AskTargetsTest = class
  strict private
    FRoot: string;
    function Ask(const pQuestion, pTarget, pTo: string; out pExit: Integer): string;
    function Refusal(const pQuestion, pTarget: string; const pTo: string = ''): string;
  public
    /// <summary>Two units with a Save each, a form with one event, and their index.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the project.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A name only one symbol has is used, in any case and also as Class.Member; the answer names it in full.</summary>
    [Test]
    [TestCase('who-calls bare', 'who-calls,Solo,,UOne.TOne.Solo')]
    [TestCase('who-calls lower case', 'who-calls,solo,,UOne.TOne.Solo')]
    [TestCase('who-calls Class.Member', 'who-calls,TOne.Save,,UOne.TOne.Save')]
    [TestCase('what-it-calls', 'what-it-calls,Solo,,UOne.TOne.Solo')]
    [TestCase('butterfly', 'butterfly,TTwo.Save,,UTwo.TTwo.Save')]
    [TestCase('path, both ends', 'path,Go,Solo,UMain.Go -> UOne.TOne.Solo')]
    [TestCase('event-wiring', 'event-wiring,TFormMain,,UMain.TFormMain')]
    [TestCase('touches-tables', 'touches-tables,LoadRows,,UMain.LoadRows')]
    [TestCase('who-writes Class.Member', 'who-writes,TOne.FTotal,,TARGET UOne.TOne.FTotal')]
    [TestCase('change-impact Class.Member', 'change-impact,tone.solo,,TARGET UOne.TOne.Solo')]
    procedure OneHitIsUsed(const pQuestion, pTarget, pTo, pNamed: string);
    /// <summary>A name several symbols have: refused with exit 1, every candidate with file and line, and how many there are.</summary>
    [Test]
    [TestCase('who-calls', 'who-calls,Save,')]
    [TestCase('what-it-calls', 'what-it-calls,Save,')]
    [TestCase('butterfly', 'butterfly,Save,')]
    [TestCase('path, start', 'path,Save,UOne.Leaf')]
    [TestCase('path, end', 'path,UMain.Go,Save')]
    [TestCase('touches-tables', 'touches-tables,Save,')]
    [TestCase('effects', 'effects,Save,')]
    [TestCase('implementors', 'implementors,Save,')]
    procedure SeveralHitsAreListed(const pQuestion, pTarget, pTo: string);
    /// <summary>Overloads share one qualified name: who-calls lists both and does not ask for a name that cannot exist.</summary>
    [Test] procedure OverloadsAreListed;
    /// <summary>A name no symbol has is refused as unknown, never as ambiguous.</summary>
    [Test] procedure UnknownNameIsNotInTheIndex;
    /// <summary>The plugin reads names, places and the rest count from the refusal; overloads and other refusals give none.</summary>
    [Test] procedure PluginReadsTheCandidates;
    /// <summary>The picked name replaces the target, or the second routine, of the command line and nothing else.</summary>
    [Test] procedure PickedNameReplacesTheTypedOne;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DragLint.Plugin.ReportText;

const
  INDEX_NAME = 'ix.sqlite';
  NOT_THERE = 'is not in this index';
  CRLF = #13#10;
  UNIT_ONE = 'unit UOne;'#13#10'interface'#13#10'type'#13#10'  TOne = class'#13#10'  private'#13#10'    FTotal: Integer;'#13#10 +
    '  public'#13#10'    procedure Save;'#13#10'    procedure Solo;'#13#10'    procedure Twice; overload;'#13#10 +
    '    procedure Twice(pCount: Integer); overload;'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure Leaf;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TOne.Save;'#13#10'begin'#13#10'  FTotal:= FTotal + 1;'#13#10'  Leaf;'#13#10'end;'#13#10 +
    'procedure TOne.Solo;'#13#10'begin'#13#10'  Leaf;'#13#10'end;'#13#10 +
    'procedure TOne.Twice;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TOne.Twice(pCount: Integer);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  UNIT_TWO = 'unit UTwo;'#13#10'interface'#13#10'type'#13#10'  TTwo = class'#13#10'  private'#13#10'    FTotal: Integer;'#13#10 +
    '  public'#13#10'    procedure Save;'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TTwo.Save;'#13#10'begin'#13#10'  FTotal:= 2;'#13#10'end;'#13#10'end.'#13#10;
  UNIT_MAIN = 'unit UMain;'#13#10'interface'#13#10'uses Vcl.Forms, Vcl.StdCtrls, UOne, UTwo;'#13#10'type'#13#10 +
    '  TFormMain = class(TForm)'#13#10'    Button1: TButton;'#13#10'    procedure Button1Click(Sender: TObject);'#13#10'  end;'#13#10 +
    'implementation'#13#10'{$R *.dfm}'#13#10 +
    'procedure LoadRows(pQuery: TFDQuery);'#13#10'begin'#13#10'  pQuery.SQL.Text:= ''SELECT NAME FROM CUSTOMER'';'#13#10 +
    '  pQuery.Open;'#13#10'end;'#13#10 +
    'procedure Go;'#13#10'var'#13#10'  One: TOne;'#13#10'  Two: TTwo;'#13#10'begin'#13#10'  One.Save;'#13#10'  One.Solo;'#13#10 +
    '  One.Twice;'#13#10'  Two.Save;'#13#10'  LoadRows(nil);'#13#10'end;'#13#10 +
    'procedure TFormMain.Button1Click(Sender: TObject);'#13#10'begin'#13#10'  Go;'#13#10'end;'#13#10'end.'#13#10;
  FORM_MAIN = 'object FormMain: TFormMain'#13#10'  object Button1: TButton'#13#10'    OnClick = Button1Click'#13#10'  end'#13#10'end'#13#10;
  PROGRAM_APP = 'program App;'#13#10'uses UOne in ''UOne.pas'', UTwo in ''UTwo.pas'', UMain in ''UMain.pas'' {FormMain};'#13#10 +
    'begin'#13#10'end.'#13#10;
  PROJECT_APP = '<Project><ItemGroup><DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile>' +
    '<DCCReference Include="UOne.pas"/><DCCReference Include="UTwo.pas"/><DCCReference Include="UMain.pas"/></ItemGroup></Project>';

procedure TDLV270Idefix27AskTargetsTest.SetupFixture;

  procedure Put(const pName, pText: string);
  begin
    TFile.WriteAllText(TPath.Combine(FRoot, pName), pText, TEncoding.ASCII);
  end;

begin
  FRoot:= TPath.Combine(TPath.GetTempPath, 'idefix27-ask-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FRoot);
  Put('UOne.pas', UNIT_ONE);
  Put('UTwo.pas', UNIT_TWO);
  Put('UMain.pas', UNIT_MAIN);
  Put('UMain.dfm', FORM_MAIN);
  Put('App.dpr', PROGRAM_APP);
  Put('App.dproj', PROJECT_APP);
  var Res: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(FRoot, 'App.dproj'),
    '--db', TPath.Combine(FRoot, INDEX_NAME)], FRoot);
  Assert.AreEqual(0, Res.ExitCode, Res.StdOut + Res.StdErr);
end;

procedure TDLV270Idefix27AskTargetsTest.TearDownFixture;
begin
  if TDirectory.Exists(FRoot) then TDirectory.Delete(FRoot, True);
end;

function TDLV270Idefix27AskTargetsTest.Ask(const pQuestion, pTarget, pTo: string; out pExit: Integer): string;
begin
  var Args: TArray<string>:= ['ask', pQuestion, '--target', pTarget, '--db', TPath.Combine(FRoot, INDEX_NAME),
    '--out-root', TPath.Combine(FRoot, 'out'), '--plain'];
  if pTo <> '' then Args:= Args + ['--to', pTo];
  var Res: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Args, FRoot);
  pExit:= Res.ExitCode;
  Result:= Res.StdOut + Res.StdErr;
end;

function TDLV270Idefix27AskTargetsTest.Refusal(const pQuestion, pTarget, pTo: string): string;
var
  Code: Integer;
begin
  Result:= Ask(pQuestion, pTarget, pTo, Code);
  Assert.AreEqual(1, Code, Result);
end;

procedure TDLV270Idefix27AskTargetsTest.OneHitIsUsed(const pQuestion, pTarget, pTo, pNamed: string);
var
  Code: Integer;
begin
  var Text: string:= Ask(pQuestion, pTarget, pTo, Code);
  Assert.AreEqual(0, Code, Text);
  Assert.Contains(Text, pNamed);
end;

procedure TDLV270Idefix27AskTargetsTest.SeveralHitsAreListed(const pQuestion, pTarget, pTo: string);
begin
  var Text: string:= Refusal(pQuestion, pTarget, pTo);
  Assert.Contains(Text, 'Save is ambiguous -- 2 symbols share that name: ');
  Assert.Contains(Text, 'UOne.TOne.Save at UOne.pas:8');
  Assert.Contains(Text, 'UTwo.TTwo.Save at UTwo.pas:8');
end;

procedure TDLV270Idefix27AskTargetsTest.OverloadsAreListed;
begin
  var Text: string:= Refusal('who-calls', 'Twice');
  Assert.Contains(Text, 'UOne.TOne.Twice is ambiguous -- 2 symbols share that name: ');
  Assert.Contains(Text, 'UOne.pas:10; ');
  Assert.Contains(Text, 'UOne.pas:11. ');
  Assert.Contains(Text, 'overloads');
  Assert.DoesNotContain(Text, 'Pass a fully qualified name');
end;

procedure TDLV270Idefix27AskTargetsTest.UnknownNameIsNotInTheIndex;
begin
  Assert.Contains(Refusal('effects', 'NoSuchName'), 'NoSuchName ' + NOT_THERE);
  Assert.Contains(Refusal('touches-tables', 'NoSuchName'), 'NoSuchName ' + NOT_THERE);
  Assert.Contains(Refusal('who-calls', 'TOne.NoSuchName'), 'symbol not found: TOne.NoSuchName');
  Assert.Contains(Refusal('who-writes', 'TNone.FTotal'), 'TNone.FTotal ' + NOT_THERE);
end;

procedure TDLV270Idefix27AskTargetsTest.PluginReadsTheCandidates;
var
  Name  : string;
  Places: TArray<string>;
  More  : Integer;
begin
  var Names: TArray<string>:= AmbiguousTargetsOf('drag-lint: a note' + CRLF + Refusal('who-calls', 'Save'), Name, Places, More);
  Assert.AreEqual('Save', Name);
  Assert.AreEqual(2, Integer(Length(Names)));
  Assert.AreEqual('UOne.TOne.Save', Names[0]);
  Assert.AreEqual('UTwo.TTwo.Save at UTwo.pas:8', Places[1]);
  Assert.AreEqual(0, More);

  Names:= AmbiguousTargetsOf('ask-report: Add is ambiguous -- 9 symbols share that name: U.Add<T> at U.pas:3; V.TSet.Add at V.pas:4; ' +
    '+7 more. Pass a fully qualified name.', Name, Places, More);
  Assert.AreEqual(2, Integer(Length(Names)));
  Assert.AreEqual('U.Add', Names[0]);
  Assert.AreEqual('V.TSet.Add', Names[1]);
  Assert.AreEqual(7, More);

  Assert.AreEqual(0, Integer(Length(AmbiguousTargetsOf(Refusal('who-calls', 'Twice'), Name, Places, More))));
  Assert.AreEqual(0, Integer(Length(AmbiguousTargetsOf(Refusal('who-calls', 'NoSuchName'), Name, Places, More))));
end;

procedure TDLV270Idefix27AskTargetsTest.PickedNameReplacesTheTypedOne;
begin
  var Cmd: string:= BuildAskCmdLine('dl.exe', 'path', 'Save', 'C:\Save.pas', 'Load');
  Assert.AreEqual(BuildAskCmdLine('dl.exe', 'path', 'U.T.Save', 'C:\Save.pas', 'Load'), AskCmdLineOnTarget(Cmd, 'Save', 'U.T.Save'));
  Assert.AreEqual(BuildAskCmdLine('dl.exe', 'path', 'Save', 'C:\Save.pas', 'U.T.Load'), AskCmdLineOnTarget(Cmd, 'Load', 'U.T.Load'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270Idefix27AskTargetsTest);

end.