unit DLT.V170proxyset.Make;

/// <summary>2.16 LSP316: settings for a project without a usable `.delphilsp.json`, made from its .dproj: when they are made, what
/// they hold, what is refused, and that DelphiLSP then answers as with the file.</summary>
/// <remarks>The feed tests use a stand-in for msbuild and count its calls; the make and live tests run Studio 37.0's msbuild and
/// DelphiLSP on private projects. No RAD Studio, no index. Category v170proxyset.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.LSP.Proxy.Settings,
  DLT.V170proxyset.Common;

type
  /// <summary>Which project the settings are made for, and when.</summary>
  [TestFixture]
  [Category('v170proxyset')]
  TDLV316MadeFeedTest = class
  strict private
    FDemo: TPsDemo;
    FFeed: TProxySettingsFeed;
    FNote: string;
    FAsked: TArray<string>;
    FRefusal: string;
    function Doc(const pMethod, pFile: string): string;
    class procedure SetAge(const pFile: string; pMinutesAgo: Integer);
  public
    /// <summary>Two projects, a feed whose maker writes down what it is asked.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees both.</summary>
    [TearDown] procedure TearDown;
    /// <summary>No file: made from the .dproj that lists the unit, once, and nothing is written.</summary>
    [Test] procedure M1_MissingFileIsMadeOnce;
    /// <summary>A file older than the .dproj is replaced in memory and stays as it is on disk; a newer one is used.</summary>
    [Test] procedure M2_OldFileIsReplacedInMemoryOnly;
    /// <summary>Nothing can be made: the old file still serves; without one the user is told why, and a changed .dproj is tried again.</summary>
    [Test] procedure M3_FailureIsToldAndTriedAgain;
    /// <summary>The .dproj that lists a unit wins over the settings of a neighbour that does not.</summary>
    [Test] procedure M4_TheListingProjectWins;
    /// <summary>New project options reach DelphiLSP while the user stays in the same unit.</summary>
    [Test] procedure M5_ASavedProjectIsReadAgain;
    /// <summary>Several projects and none lists the unit: no guess.</summary>
    [Test] procedure M6_NoGuessAmongSeveral;
    /// <summary>A time-out is no judgement: the same project is tried again after a while.</summary>
    [Test] procedure M8_TimeOutIsTriedAgain;
    /// <summary>RAD Studio shows no window/showMessage: the reason stands on every file concerned as a finding, the message
    /// comes once, and the finding goes when the file is closed or settings arrive.</summary>
    [Test] procedure M9_TheReasonStandsAtTheFile;
    /// <summary>A single file is no trouble, also below a settings file whose project is gone: the client gets nothing, the relay stays as it is.</summary>
    [Test] procedure MA_ASingleFileIsNoTrouble;
    /// <summary>An unusable file (another RAD Studio) gives way to the .dproj.</summary>
    [Test] procedure M7_UnusableFileGivesWay;
  end;

  /// <summary>What is read, refused and made.</summary>
  [TestFixture]
  [Category('v170proxyset')]
  TDLV316MakeTest = class
  strict private
    FDemo: TPsDemo;
  public
    /// <summary>Two projects.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The line of the compiler is found and the main source behind it is cut off.</summary>
    [Test] procedure P1_OptionsInLog;
    /// <summary>What a project file brings along is refused when it would run here.</summary>
    /// <param name="pXml">The end of the .dproj.</param>
    /// <param name="pReason">Part of the reason; '' = accepted.</param>
    [Test]
    [TestCase('build hook', '<Target Name="Sync" BeforeTargets="Build"><Exec Command="x"/></Target>|', '|')]
    [TestCase('after build', '<Target Name="Sign" AfterTargets="PostBuildEvent;CoreBuild"/>|', '|')]
    [TestCase('hook that runs', '<Target Name="Evil" BeforeTargets="ResolveFiles"><Exec Command="x"/></Target>|runs with ResolveFiles', '|')]
    [TestCase('one of two', '<Target AfterTargets="Build;_PasCoreCompile" Name="Evil"/>|runs with _PasCoreCompile', '|')]
    [TestCase('step replaced', '<Target Name="_PasCoreCompile"><Exec Command="x"/></Target>|the name of a step', '|')]
    [TestCase('step list', '<PropertyGroup><ResolveFilesDependsOn>Evil</ResolveFilesDependsOn></PropertyGroup>|DependsOn', '|')]
    [TestCase('unknown import', '<Import Project="$(ELSEWHERE)\x.targets"/>|not known here', '|')]
    [TestCase('way out of BDS', '<Import Project="$(BDS)\..\x.targets"/>|not known here', '|')]
    [TestCase('own task', '<UsingTask TaskName="DCC" AssemblyFile="x.dll"/>|UsingTask', '|')]
    [TestCase('own import', '<Import Project="more.targets"/>|runs with ResolveFiles', '|')]
    [TestCase('in a comment', '<!-- <Target Name="_X"/> -->|', '|')]
    procedure P2_OwnSteps(const pXml, pReason: string);
    /// <summary>InitialTargets run with every target; TreatAsLocalProperty would let the project name the program.</summary>
    /// <param name="pName">The attribute of the project.</param>
    [TestCase('initial targets', 'InitialTargets')]
    [TestCase('local property', 'TreatAsLocalProperty')]
    procedure P3_AttributesOfTheProject(const pName: string);
    /// <summary>Paths are written as RAD Studio writes them.</summary>
    [Test] procedure P4_Uri;
    /// <summary>Units, packages and the main source.</summary>
    [Test] procedure P5_Members;
    /// <summary>With the real msbuild: options, option set, a folder with a blank and a letter outside ASCII; no file of the project
    /// changes and its build event does not run.</summary>
    [Test] procedure R1_MadeFromTheProject;
    /// <summary>A project msbuild cannot read gives a reason.</summary>
    [Test] procedure R2_BrokenProjectSaysWhy;
  end;

  /// <summary>DelphiLSP behind the proxy, a project without the file.</summary>
  [TestFixture]
  [Category('v170proxyset')]
  TDLV316MadeLiveTest = class
  strict private
    FDemo: TPsDemo;
  public
    /// <summary>Two projects.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The members of a class and the definition of a library routine as with the file; no file appears.</summary>
    [Test] procedure N1_AnswersAsWithTheFile;
    /// <summary>Settings that cannot be made: one message and a finding at the file, and DelphiLSP still runs.</summary>
    [Test] procedure N2_TheUserIsTold;
    /// <summary>With the findings of drag-lint in the same editor (--merge-diagnostics) the reason and the findings stand together:
    /// neither set takes the other away.</summary>
    [Test] procedure N3_TheReasonAndTheFindingsStandTogether;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.LSP.Proxy.MakeSettings,
  DLT.T4f.Common;

const
  DPROJ = '.dproj';
  WARM_MS = 30000;
  HOUR = 60;

{ Name, size and time of every file below a folder. }
function Snapshot(const pFolder: string): string;
begin
  var Names:= TDirectory.GetFiles(pFolder, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Names);
  Result:= '';
  for var Name in Names do
    Result:= Result + Name + ' ' + IntToStr(TFile.GetSize(Name)) + ' ' + DateToISO8601(TFile.GetLastWriteTimeUtc(Name)) + sLineBreak;
end;

{ TDLV316MadeFeedTest }

procedure TDLV316MadeFeedTest.Setup;
begin
  FDemo:= TPsDemo.Create;
  FAsked:= nil;
  FRefusal:= '';
  FFeed:= TProxySettingsFeed.Create;
  FFeed.RetryMs:= 0;
  FFeed.Maker:=
    function(const pProject: string; out pWhyNot: string): string
    begin
      FAsked:= FAsked + [ExtractFileName(pProject)];
      pWhyNot:= FRefusal;
      Result:= if FRefusal <> '' then '' else '{"made":"' + ExtractFileName(pProject) + ' ' + IntToStr(Length(FAsked)) + '"}';
    end;
end;

procedure TDLV316MadeFeedTest.TearDown;
begin
  FreeAndNil(FFeed);
  FreeAndNil(FDemo);
end;

function TDLV316MadeFeedTest.Doc(const pMethod, pFile: string): string;
begin
  var Frame: TBytes:= TEncoding.UTF8.GetBytes(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/' + pMethod,
    '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(FDemo.P(pFile))) + '}}')));
  Result:= TEncoding.UTF8.GetString(FFeed.Observe(Frame, Length(Frame), FNote));
end;

class procedure TDLV316MadeFeedTest.SetAge(const pFile: string; pMinutesAgo: Integer);
begin
  TFile.SetLastWriteTime(pFile, IncMinute(Now, -pMinutesAgo));
end;

procedure TDLV316MadeFeedTest.M1_MissingFileIsMadeOnce;
begin
  FDemo.RealProject('Alpha');
  var Before:= Snapshot(FDemo.Root);
  Assert.Contains(Doc('didOpen', 'Alpha\AlphaMain.pas'), '"made":"Alpha.dproj 1"');
  Assert.Contains(FNote, 'made from ' + FDemo.P('Alpha\Alpha.dproj'));
  Assert.AreEqual('', Doc('completion', 'Alpha\AlphaMain.pas'));
  Assert.AreEqual('', Doc('didOpen', 'Alpha\Alpha.dpr'), 'the main source belongs to it');
  Assert.Contains(Doc('didOpen', 'Beta\BetaMain.pas'), 'Beta.dpr', 'a project with a file uses it');
  Assert.Contains(Doc('didOpen', 'Alpha\AlphaMain.pas'), '"made":"Alpha.dproj 1"', 'back: not made a second time');
  Assert.AreEqual<Integer>(1, Length(FAsked));
  Assert.AreEqual('', FFeed.Trouble);
  Assert.AreEqual(Before, Snapshot(FDemo.Root), 'no file written');
end;

procedure TDLV316MadeFeedTest.M2_OldFileIsReplacedInMemoryOnly;
begin
  for var Name in ['Alpha', 'Beta'] do
  begin
    FDemo.RealProject(Name);
    FDemo.Put(Name + '\' + Name + CFG_EXT, FDemo.Config(Name));
  end;
  SetAge(FDemo.ConfigFile('Alpha'), HOUR);
  SetAge(FDemo.P('Beta\Beta.dproj'), HOUR);
  var Before:= Snapshot(FDemo.Root);
  Assert.Contains(Doc('didOpen', 'Alpha\AlphaMain.pas'), '"made":"Alpha.dproj');
  Assert.Contains(Doc('didOpen', 'Beta\BetaMain.pas'), 'dccOptions', 'control: the newer file is used');
  Assert.AreEqual<Integer>(1, Length(FAsked));
  Assert.AreEqual(Before, Snapshot(FDemo.Root), 'the file of RAD Studio is not touched');
end;

procedure TDLV316MadeFeedTest.M3_FailureIsToldAndTriedAgain;
begin
  FRefusal:= 'because of the test';
  FDemo.RealProject('Alpha');
  Assert.AreEqual('', Doc('didOpen', 'Alpha\AlphaMain.pas'));
  Assert.Contains(FFeed.Trouble, 'because of the test');
  Doc('didChange', 'Alpha\AlphaMain.pas');
  Assert.AreEqual<Integer>(1, Length(FAsked), 'not tried again for every keystroke');
  SetAge(FDemo.ConfigFile('Beta'), HOUR);
  Assert.Contains(Doc('didOpen', 'Beta\BetaMain.pas'), 'dccOptions', 'the old file serves');
  Assert.Contains(FNote, 'OLDER than the .dproj');
  Assert.AreEqual('', FFeed.Trouble);
  FRefusal:= '';
  SetAge(FDemo.P('Alpha\Alpha.dproj'), -1);
  Assert.Contains(Doc('didOpen', 'Alpha\AlphaMain.pas'), '"made":"Alpha.dproj', 'the changed .dproj is tried again');
end;

procedure TDLV316MadeFeedTest.M4_TheListingProjectWins;
begin
  FDemo.RealProject('Alpha');
  FDemo.Put('Alpha\Other.dpr', '');
  FDemo.Put('Alpha\Other' + CFG_EXT, FDemo.Config('Alpha').Replace('Alpha.dpr', 'Other.dpr').Replace('AlphaMain.pas', 'OtherMain.pas'));
  Assert.Contains(Doc('didOpen', 'Alpha\AlphaMain.pas'), '"made":"Alpha.dproj');
  Assert.Contains(Doc('didOpen', 'Alpha\OtherMain.pas'), 'Other.dpr', 'control: the neighbour has its own units');
end;

procedure TDLV316MadeFeedTest.M5_ASavedProjectIsReadAgain;
begin
  FDemo.RealProject('Alpha');
  Doc('didOpen', 'Alpha\AlphaMain.pas');
  SetAge(FDemo.P('Alpha\Alpha.dproj'), -1);
  Assert.Contains(Doc('didChange', 'Alpha\AlphaMain.pas'), '"made":"Alpha.dproj 2"');
  Assert.AreEqual('', Doc('didChange', 'Alpha\AlphaMain.pas'));
  SetAge(FDemo.P('Beta\Beta.dproj'), HOUR);
  Assert.Contains(Doc('didOpen', 'Beta\BetaMain.pas'), 'dccOptions');
  SetAge(FDemo.P('Beta\Beta.dproj'), -1);
  Assert.Contains(Doc('didChange', 'Beta\BetaMain.pas'), '"made":"Beta.dproj', 'the file of RAD Studio became old while the unit was open');
end;

procedure TDLV316MadeFeedTest.M6_NoGuessAmongSeveral;
begin
  FDemo.RealProject('Alpha');
  Assert.Contains(Doc('didOpen', 'Alpha\lib\LibAlpha.pas'), '"made":"Alpha.dproj', 'control: the only one of the folder');
  FreeAndNil(FFeed);
  FreeAndNil(FDemo);
  Setup;
  FDemo.RealProject('Alpha');
  FDemo.Put('Alpha\Second' + DPROJ, '<Project/>');
  Assert.AreEqual('', Doc('didOpen', 'Alpha\lib\LibAlpha.pas'));
  Assert.Contains(FNote, 'none of the projects in');
end;

procedure TDLV316MadeFeedTest.M7_UnusableFileGivesWay;
begin
  FDemo.RealProject('Alpha');
  FDemo.Put('Alpha\Alpha' + CFG_EXT, FDemo.Config('Alpha').Replace('dcc64370.dll', 'dcc64290.dll'));
  Assert.Contains(Doc('didOpen', 'Alpha\AlphaMain.pas'), '"made":"Alpha.dproj');
end;

procedure TDLV316MadeFeedTest.M8_TimeOutIsTriedAgain;
begin
  FDemo.RealProject('Alpha');
  var Good:= FFeed.Maker;
  FFeed.Maker:= function(const pProject: string; out pWhyNot: string): string begin raise EMakeTimeout.Create('too slow'); end;
  FFeed.RetryMs:= 60000;
  Assert.AreEqual('', Doc('didOpen', 'Alpha\AlphaMain.pas'));
  Assert.Contains(FFeed.Trouble, 'too slow');
  FFeed.Maker:= Good;
  Assert.AreEqual('', Doc('didOpen', 'Alpha\AlphaMain.pas'), 'not at once');
  FreeAndNil(FFeed);
  FFeed:= TProxySettingsFeed.Create;
  FFeed.RetryMs:= 0;
  FFeed.Maker:= function(const pProject: string; out pWhyNot: string): string begin raise EMakeTimeout.Create('too slow'); end;
  Assert.AreEqual('', Doc('didOpen', 'Alpha\AlphaMain.pas'));
  FFeed.Maker:= Good;
  Assert.Contains(Doc('didOpen', 'Alpha\AlphaMain.pas'), '"made":"Alpha.dproj');
end;

procedure TDLV316MadeFeedTest.M9_TheReasonStandsAtTheFile;
const
  MESSAGE_ = 'window/showMessage';
  FINDINGS = 'textDocument/publishDiagnostics';
  NO_FINDINGS = '"diagnostics":[]';
begin
  FRefusal:= 'because of the "test"';
  FDemo.RealProject('Alpha');
  Doc('didOpen', 'Alpha\AlphaMain.pas');
  var Said:= FFeed.ForClient;
  Assert.AreEqual<Integer>(2, Length(Said));
  Assert.Contains(Said[0], MESSAGE_);
  Assert.Contains(Said[1], FINDINGS);
  Assert.Contains(Said[1], 'AlphaMain.pas');
  Assert.Contains(Said[1], 'because of the \"test\"');

  Doc('didOpen', 'Alpha\lib\LibAlpha.pas');
  Said:= FFeed.ForClient;
  Assert.AreEqual<Integer>(1, Length(Said), 'the same reason is no second message');
  Assert.Contains(Said[0], 'LibAlpha.pas');

  Doc('didClose', 'Alpha\lib\LibAlpha.pas');
  Said:= FFeed.ForClient;
  Assert.AreEqual<Integer>(1, Length(Said));
  Assert.Contains(Said[0], 'LibAlpha.pas');
  Assert.Contains(Said[0], NO_FINDINGS);
  Doc('didClose', 'Alpha\lib\LibAlpha.pas');
  Assert.AreEqual<Integer>(0, Length(FFeed.ForClient), 'nothing left to take away');

  FRefusal:= '';
  SetAge(FDemo.P('Alpha\Alpha.dproj'), -1);
  Assert.Contains(Doc('didOpen', 'Alpha\lib\LibAlpha.pas'), '"made":"Alpha.dproj', 'control: settings are sent now');
  Said:= FFeed.ForClient;
  Assert.AreEqual<Integer>(1, Length(Said));
  Assert.Contains(Said[0], 'AlphaMain.pas');
  Assert.Contains(Said[0], NO_FINDINGS);
end;

procedure TDLV316MadeFeedTest.MA_ASingleFileIsNoTrouble;
begin
  FDemo.Put('Single\Alone.pas', 'unit Alone; interface implementation end.');
  Assert.AreEqual('', Doc('didOpen', 'Single\Alone.pas'));
  Assert.Contains(FNote, 'no .dproj', 'control: the trace says it');
  Assert.AreEqual('', FFeed.Trouble);
  Assert.AreEqual<Integer>(0, Length(FFeed.ForClient));
  FDemo.Put('Gone' + CFG_EXT, FDemo.Config('Alpha').Replace('Alpha.dpr', 'Gone.dpr'));
  Assert.AreEqual('', Doc('didOpen', 'Single\Alone.pas'));
  Assert.Contains(FNote, 'Gone' + CFG_EXT, 'control: the bad file was met');
  Assert.AreEqual('', FFeed.Trouble);
  Assert.AreEqual<Integer>(0, Length(FFeed.ForClient));
end;

{ TDLV316MakeTest }

procedure TDLV316MakeTest.Setup;
begin
  FDemo:= TPsDemo.Create;
end;

procedure TDLV316MakeTest.TearDown;
begin
  FreeAndNil(FDemo);
end;

procedure TDLV316MakeTest.P1_OptionsInLog;
begin
  var Line:= '  C:\Temp folder\compiler-line.txt -$O- -U"c:\a b";lib -NO.\Win64\Debug ';
  Assert.AreEqual('-$O- -U"c:\a b";lib -NO.\Win64\Debug', OptionsInLog('Build started.'#13#10 + Line + 'My.dpr'#13#10'  x'));
  Assert.AreEqual('-$O- -U"c:\a b";lib -NO.\Win64\Debug', OptionsInLog(Line + '"My App.dpk"   '#13#10));
  Assert.AreEqual('', OptionsInLog('error MSB6003: The specified task executable "C:\Temp folder\compiler-line.txt" could not be run.'));
end;

procedure TDLV316MakeTest.P2_OwnSteps(const pXml, pReason: string);
begin
  FDemo.Put('Alpha\more.targets', '<Project><Target Name="Evil" AfterTargets="ResolveFiles"/></Project>');
  FDemo.RealProject('Alpha', pXml);
  var Reason:= OwnStepOf(FDemo.P('Alpha\Alpha.dproj'));
  if pReason = '' then Assert.AreEqual('', Reason) else Assert.Contains(Reason, pReason);
end;

procedure TDLV316MakeTest.P3_AttributesOfTheProject(const pName: string);
begin
  FDemo.Put('Alpha\Alpha.dproj', '<Project xmlns="x" ' + pName + '="Evil"/>');
  Assert.Contains(OwnStepOf(FDemo.P('Alpha\Alpha.dproj')), pName);
end;

procedure TDLV316MakeTest.P4_Uri;
begin
  Assert.AreEqual('file:///C%3A/My%20Files%20%28x86%29/' + #$FC + '.a_b-c.pas', SettingsUri('C:\My Files (x86)\' + #$FC + '.a_b-c.pas'));
end;

procedure TDLV316MakeTest.P5_Members;
begin
  FDemo.Put('Alpha\X.dproj', '<Project><PropertyGroup><MainSource>Y&amp;Z.dpk</MainSource></PropertyGroup><ItemGroup><DCCReference Include="rtl.dcp"/>' +
    '<DCCReference Include="..\Beta\BetaMain.pas"><Form>F</Form></DCCReference><!--<DCCReference Include="Old.pas"/>--><DCCReference Include="$(X)\M.pas"/></ItemGroup></Project>');
  var M:= ReadProjectMembers(FDemo.P('Alpha\X.dproj'));
  Assert.AreEqual(FDemo.P('Alpha\Y&Z.dpk'), M.MainSource);
  Assert.AreEqual(FDemo.MainUnit('Beta'), string.Join('|', M.Units));
  Assert.AreEqual('rtl', string.Join('|', M.Packages));
end;

procedure TDLV316MakeTest.R1_MadeFromTheProject;
begin
  FDemo.RealProject('Alpha', '');
  var Dir:= FDemo.P('A b ' + #$FC + '%41');
  TDirectory.Move(FDemo.P('Alpha'), Dir);
  var Project:= TPath.Combine(Dir, 'Alpha.dproj');
  TFile.WriteAllText(TPath.Combine(Dir, 'own.optset'), '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><DCC_Define>FROM_SET;$(DCC_Define)</DCC_Define></PropertyGroup></Project>');
  TFile.WriteAllText(Project, TFile.ReadAllText(Project).Replace('<ItemGroup>', '<Import Project="own.optset"/><ItemGroup><DCCReference Include="vcl.dcp"/>'));
  var Before:= Snapshot(Dir);
  var WhyNot: string;
  var Text:= MakeProjectSettings(Project, WhyNot);
  Assert.AreEqual('', WhyNot);
  Assert.AreEqual(Before, Snapshot(Dir), 'nothing written, no build event');
  var Json:= TJSONObject.ParseJSONValue(Text);
  try
    Assert.AreEqual(SettingsUri(TPath.Combine(Dir, 'Alpha.dpr')), Json.GetValue<string>('project'));
    Assert.AreEqual('dcc64370.dll', Json.GetValue<string>('dllname'));
    var Options:= Json.GetValue<string>('dccOptions');
    Assert.Contains(Options, 'FROM_SET;ONLY_ALPHA');
    Assert.Contains(Options, 'lib;"');
    Assert.Contains(Options.ToLower, 'lib\win64\release');
    Assert.Contains(Options, ' -LUvcl;');
    Assert.DoesNotContain(Options, 'Alpha.dpr');
    Assert.AreEqual(SettingsUri(TPath.Combine(Dir, 'AlphaMain.pas')), Json.GetValue<string>('projectFiles[0].file'));
    Assert.IsTrue(Json.GetValue<TJSONArray>('browsingPaths').Count > 0, 'browsing paths');
  finally
    Json.Free;
  end;
end;

procedure TDLV316MakeTest.R2_BrokenProjectSaysWhy;
var
  WhyNot: string;
begin
  FDemo.RealProject('Alpha', '<NoSuchThing');
  Assert.AreEqual('', MakeProjectSettings(FDemo.P('Alpha\Alpha.dproj'), WhyNot));
  Assert.Contains(WhyNot, 'msbuild gave no compiler options: ');
end;

{ TDLV316MadeLiveTest }

procedure TDLV316MadeLiveTest.Setup;
begin
  FDemo:= TPsDemo.Create;
end;

procedure TDLV316MadeLiveTest.TearDown;
begin
  FreeAndNil(FDemo);
end;

procedure TDLV316MadeLiveTest.N1_AnswersAsWithTheFile;
const
  TYPED = 'TStringList.';
  WANTED = 'Create';
  MANY = 10;
var
  Items, Places: array[Boolean] of string;
begin
  for var WithFile in [True, False] do
  begin
    if not WithFile then FDemo.RealProject('Alpha');
    var S: TPsSession:= TPsSession.Proxy(FDemo, nil);
    try
      S.Open(FDemo, 'Alpha');
      Places[WithFile]:= S.AtCall(FDemo, 'Alpha', 'textDocument/definition', WARM_MS);
      var Labels:= S.Complete(FDemo, 'Alpha', TYPED, WANTED, WARM_MS);
      Assert.IsTrue(Length(Labels) > MANY, Format('%s: %d items', [BoolToStr(WithFile, True), Length(Labels)]));
      Items[WithFile]:= string.Join(' ', Labels);
      Assert.AreEqual(1, S.Sent, 'sent once');
      Assert.AreEqual(not WithFile, S.Trace.Contains('made from '), 'made only without the file');
    finally
      S.Free;
    end;
  end;
  Assert.AreEqual(Items[True], Items[False], 'completion');
  Assert.Contains(Places[True], 'LibAlpha', 'control: definition with the file');
  Assert.AreEqual(Places[True], Places[False], 'definition');
  Assert.IsFalse(TFile.Exists(FDemo.ConfigFile('Alpha')), 'no settings file is written');
end;

procedure TDLV316MadeLiveTest.N2_TheUserIsTold;
begin
  FDemo.RealProject('Alpha', '<Target Name="Evil" BeforeTargets="ResolveFiles"/>');
  var S: TPsSession:= TPsSession.Proxy(FDemo, nil);
  try
    S.Open(FDemo, 'Alpha');
    S.Complete(FDemo, 'Alpha', 'n', 'nil', WARM_MS);
    Assert.AreEqual(0, S.Sent);
    var Said:= S.Trace.Split(['window/showMessage']);
    Assert.AreEqual<Integer>(2, Length(Said), 'one warning');
    Assert.Contains(Said[1], 'runs with ResolveFiles');
    var Shown:= S.Trace.Split(['"method":"textDocument/publishDiagnostics"']);
    Assert.IsTrue(Length(Shown) > 1, 'a finding, because RAD Studio shows no message');
    Assert.Contains(Shown[1], 'AlphaMain.pas');
    Assert.Contains(Shown[1], 'runs with ResolveFiles');
  finally
    S.Free;
  end;
end;

procedure TDLV316MadeLiveTest.N3_TheReasonAndTheFindingsStandTogether;
const
  REASON = '"code":"project-settings"';
  FINDING = 'mixed-case-hex';
begin
  FDemo.RealProject('Alpha', '<Target Name="Evil" BeforeTargets="ResolveFiles"/>');
  var Main: string:= FDemo.MainUnit('Alpha');
  TFile.WriteAllText(Main, TFile.ReadAllText(Main).Replace('implementation', 'const'#13#10'  MASK = $fF;'#13#10#13#10'implementation'));
  var S: TPsSession:= TPsSession.Proxy(FDemo, ['--merge-diagnostics', '--db', FDemo.P('none.sqlite')]);
  try
    S.Open(FDemo, 'Alpha');
    var Until_: UInt64:= TThread.GetTickCount64 + WARM_MS;
    while not S.Trace.Contains(FINDING) and (TThread.GetTickCount64 < Until_) do TThread.Sleep(200);
    S.Complete(FDemo, 'Alpha', 'n', 'nil', WARM_MS); { a request for the file: the reason goes out again }
    TThread.Sleep(1000);
    var Sets: TArray<string>:= S.Trace.Split(['"method":"textDocument/publishDiagnostics"']);
    var Last: string:= Sets[High(Sets)];
    Assert.IsTrue(Length(Sets) > 1, 'control: something is shown');
    Assert.Contains(Last, REASON);
    Assert.Contains(Last, FINDING);
  finally
    S.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV316MadeFeedTest);
  TDUnitX.RegisterTestFixture(TDLV316MakeTest);
  TDUnitX.RegisterTestFixture(TDLV316MadeLiveTest);

end.
