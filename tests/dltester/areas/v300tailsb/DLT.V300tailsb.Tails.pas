unit DLT.V300tailsb.Tails;

/// <summary>2.10 TAILS300B: lint-all --companion-db, the note of the language server after a change of the project, the caller rows of a hover, and the
/// options of the test driver.</summary>
/// <remarks>Category v300tailsb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>One test per repaired point.</summary>
  [TestFixture]
  [Category('v300tailsb')]
  TDLV300TailsBTest = class
  strict private
    FWork: string;
    FApp : string;
    procedure Put(const pName, pText: string);
    function Run(const pArguments: TArray<string>): TDLRunResult;
    function IndexOf(const pProgram, pText: string): string;
    function LintApp(const pCompanions: TArray<string>): TDLRunResult;
    function RunBatteryCopy(const pArguments: string): Boolean;
  public
    /// <summary>Writes and indexes the application: ISink with the one implementor TFileSink.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without the option the interface is reported, with the index of the test program it is not.</summary>
    [Test] procedure Companion_TestDoubleCounts;
    /// <summary>A companion that holds only the heir of the project keeps the finding, which names the companion.</summary>
    [Test] procedure Companion_SameHeirKeepsTheFinding;
    /// <summary>An interface of the same name in another source file is another type.</summary>
    [Test] procedure Companion_NamesakeKeepsTheFinding;
    /// <summary>Two companions: one heir in the second is enough.</summary>
    [Test] procedure Companion_SecondOneIsAsked;
    /// <summary>A companion that is missing or no index ends the run with exit 2 and is named.</summary>
    [Test] procedure Companion_UnreadableIsRefused;
    /// <summary>A change of the project is announced to the client at once, not with the next opened document.</summary>
    [Test] procedure Proxy_ProjectSwitchIsAnnouncedAtOnce;
    /// <summary>A hover answer holds at most 200 caller rows of each kind, and the calls of the hovered method are among them.</summary>
    [Test] procedure Hover_CallerRowsAreLimited;
    /// <summary>An option of the test driver without its value is refused by name; it does not take the next option for the value.</summary>
    [Test] procedure Battery_OptionWithoutValueIsNamed;
    /// <summary>battery.bat --no-build starts the driver that is there; without the option it builds it first.</summary>
    [Test] procedure Battery_NoBuildBuildsNothing;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  Winapi.Windows,
  DRagLint.LSP.Server,
  DLT.T2c4.Common,
  DLT.T4e.BuiltExes,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

// positive-control: speculative-generality
const
  AREA = 'v300tailsb';
  RULE = 'speculative-generality';
  EXIT_REFUSED = 2;
  LIMIT_MS = 120000;
  STUB_SAYS = 'FATAL';
  { ~ = line end }
  SINK_UNIT = 'unit USink;~interface~type~  ISink = interface~    [''{6B1D0C35-9B0E-4C5B-8F5E-0A4D7F2B9C11}'']~    procedure Put(const AText: string);~  end;~' +
    'implementation~end.~';
  FILE_UNIT = 'unit UFileSink;~interface~uses USink;~type~  TFileSink = class(TInterfacedObject, ISink)~  public~    procedure Put(const AText: string);~  end;~' +
    'implementation~procedure TFileSink.Put(const AText: string);~begin~  Writeln(AText);~end;~end.~';
  FAKE_UNIT = 'unit UFakeSink;~interface~uses USink;~type~  TFakeSink = class(TInterfacedObject, ISink)~  public~    procedure Put(const AText: string);~  end;~' +
    'implementation~procedure TFakeSink.Put(const AText: string);~begin~end;~end.~';
  APP_TEXT = 'program App;~uses~  USink in ''USink.pas'',~  UFileSink in ''UFileSink.pas'';~begin~end.~';
  TESTS_TEXT = 'program AppTests;~uses~  USink in ''USink.pas'',~  UFileSink in ''UFileSink.pas'',~  UFakeSink in ''UFakeSink.pas'';~begin~end.~';
  OTHER_TEXT = 'program Other;~uses~  USink in ''USink.pas'',~  UFakeSink in ''..\UFakeSink.pas'';~begin~end.~';

procedure TDLV300TailsBTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  Put('USink.pas', SINK_UNIT);
  Put('UFileSink.pas', FILE_UNIT);
  Put('UFakeSink.pas', FAKE_UNIT);
  FApp:= IndexOf('App.dpr', APP_TEXT);
end;

procedure TDLV300TailsBTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV300TailsBTest.Put(const pName, pText: string);
begin
  var Path: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(ExtractFileDir(Path));
  TDLWorkDir.WriteAsciiCrlf(Path, pText.Replace('~', #10));
end;

function TDLV300TailsBTest.Run(const pArguments: TArray<string>): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArguments, FWork);
end;

{ Writes the program pProgram and returns its index. }
function TDLV300TailsBTest.IndexOf(const pProgram, pText: string): string;
begin
  Put(pProgram, pText);
  Result:= TPath.Combine(FWork, ChangeFileExt(pProgram, '.sqlite'));
  var R: TDLRunResult:= Run(['index', '--project', TPath.Combine(FWork, pProgram), '--db', Result]);
  Assert.AreEqual(0, Integer(R.ExitCode), R.Both);
end;

function TDLV300TailsBTest.LintApp(const pCompanions: TArray<string>): TDLRunResult;
begin
  var Arguments: TArray<string>:= ['lint-all', '--db', FApp, '--library-db', 'none', '--rule', RULE];
  for var Companion: string in pCompanions do Arguments:= Arguments + ['--companion-db', Companion];
  Result:= Run(Arguments);
end;

procedure TDLV300TailsBTest.Companion_TestDoubleCounts;
begin
  var Alone: TDLRunResult:= LintApp([]);
  Assert.IsTrue(Alone.Both.Contains('ISink has exactly one implementor'), 'control: without the option it is reported; ' + Alone.Both);
  Assert.IsFalse(Alone.Both.Contains('No other heir'), 'nothing was asked');
  var R: TDLRunResult:= LintApp([IndexOf('AppTests.dpr', TESTS_TEXT)]);
  Assert.AreEqual(0, Integer(R.ExitCode), R.Both);
  Assert.IsFalse(R.Both.Contains('ISink'), 'TFakeSink of the test program is a second implementor; ' + R.Both);
end;

procedure TDLV300TailsBTest.Companion_SameHeirKeepsTheFinding;
begin
  var Copy: string:= TPath.Combine(FWork, 'Same.sqlite');
  TFile.Copy(FApp, Copy);
  var R: TDLRunResult:= LintApp([Copy]);
  Assert.IsTrue(R.Both.Contains('ISink has exactly one implementor') and R.Both.Contains('No other heir in Same.sqlite either.'), R.Both);
end;

procedure TDLV300TailsBTest.Companion_NamesakeKeepsTheFinding;
begin
  Put('other\USink.pas', SINK_UNIT);
  var R: TDLRunResult:= LintApp([IndexOf('other\Other.dpr', OTHER_TEXT)]);
  Assert.IsTrue(R.Both.Contains('ISink has exactly one implementor'), R.Both);
end;

procedure TDLV300TailsBTest.Companion_SecondOneIsAsked;
begin
  var Copy: string:= TPath.Combine(FWork, 'Same.sqlite');
  TFile.Copy(FApp, Copy);
  var R: TDLRunResult:= LintApp([Copy, IndexOf('AppTests.dpr', TESTS_TEXT)]);
  Assert.AreEqual(0, Integer(R.ExitCode), R.Both);
  Assert.IsFalse(R.Both.Contains('ISink'), R.Both);
end;

procedure TDLV300TailsBTest.Companion_UnreadableIsRefused;
begin
  var R: TDLRunResult:= LintApp([TPath.Combine(FWork, 'gone.sqlite')]);
  Assert.AreEqual(EXIT_REFUSED, Integer(R.ExitCode), R.Both);
  Assert.IsTrue(R.Both.Contains('--companion-db does not exist') and R.Both.Contains('gone.sqlite'), R.Both);
  R:= LintApp([TPath.Combine(FWork, 'USink.pas')]);
  Assert.AreEqual(EXIT_REFUSED, Integer(R.ExitCode), R.Both);
  Assert.IsTrue(R.Both.Contains('--companion-db') and R.Both.Contains('USink.pas') and R.Both.Contains('Nothing was answered'), R.Both);
end;

procedure TDLV300TailsBTest.Proxy_ProjectSwitchIsAnnouncedAtOnce;
begin
  Put('Second.dpr', 'program Second;~begin~end.~');
  var Said: TStringList:= TStringList.Create;
  var Server: TLSPServer:= TLSPServer.Create(TArray<string>.Create(FApp));
  try
    Server.EnableProxyNotices(
      procedure(pJson: string)
      begin
        Said.Add(pJson);
      end);
    Server.AnnounceProxyOpen(TPath.Combine(FWork, 'USink.pas'));
    Assert.IsTrue(Said.Text.Contains('draglint/context'), 'control: the open document was announced; ' + Said.Text);
    Said.Clear;
    Server.ApplyClientSettingsFile(TPath.Combine(FWork, 'Second.delphilsp.json'));
    Assert.IsTrue(Said.Text.Contains('draglint/context') and Said.Text.Contains('Second.dpr'), 'the change waits for the next document: ' + Said.Text);
  finally
    Server.Free;
    Said.Free;
  end;
end;

procedure TDLV300TailsBTest.Hover_CallerRowsAreLimited;
const
  OTHER_CALLS = 260;
  OWN_CALLS = 3;
  SHOWN = 200;
  FIRST_ID = 11; { TT4s1.Lsp numbers its requests from here }
  KIND_KEYS: array [0..1] of string = ('resolvedCallers', 'nameCallers');
begin
  { 260 calls of TOther.Hit stand before the 3 calls of TMine.Hit }
  var Text: string:= 'unit UMany;~interface~type~  TOther = class~  public~    procedure Hit;~  end;~  TMine = class~  public~    procedure Hit;~  end;~' +
    'procedure Go(AOther: TOther; AMine: TMine);~implementation~procedure TOther.Hit;~begin~end;~procedure TMine.Hit;~begin~end;~' +
    'procedure Go(AOther: TOther; AMine: TMine);~begin~' + DupeString('  AOther.Hit;~', OTHER_CALLS) + DupeString('  AMine.Hit;~', OWN_CALLS) + 'end;~end.~';
  var Fixture: TC4Fx:= TC4Fx.Create(AREA + '-hover');
  var Answer: TT4fRpcResult:= nil;
  try
    Fixture.Put('src\UMany.pas', Text.Replace('~', #13#10));
    Assert.AreEqual(0, TT4s1.Idx(Fixture, Fixture.P('src'), ''));
    var Line: Integer:= TT4s1.Line0(Fixture.Text('src\UMany.pas'), 'AMine.Hit;');
    Answer:= TT4s1.Lsp(Fixture, [TT4fLspReq.Req('draglint/hoverBundle',
      TT4fRpc.PosParams('file:///' + Fixture.P('src\UMany.pas').Replace('\', '/'), Line, '  AMine.H'.Length))]);
    var Bundle: TJSONValue:= Answer.ResultOf(FIRST_ID);
    Assert.IsTrue(TT4s1.Str(Bundle, 'qname').EndsWith('TMine.Hit'), 'control: the hovered method');
    for var Key: string in KIND_KEYS do
    begin
      var Rows: TArray<TJSONValue>:= TT4s1.Arr(Bundle, Key);
      var Own:= 0;
      for var Row: TJSONValue in Rows do
        if TT4s1.Str(Row, 'code').StartsWith('AMine.') then Inc(Own);
      Assert.AreEqual(SHOWN, Integer(Length(Rows)), Key);
      Assert.AreEqual(OWN_CALLS, Own, Key + ': the calls of the hovered method');
      Assert.IsTrue(StrToIntDef(TT4s1.Str(Bundle, Key + 'Total'), 0) >= OTHER_CALLS + OWN_CALLS, Key + 'Total');
    end;
  finally
    Answer.Free;
    Fixture.Free;
  end;
end;

procedure TDLV300TailsBTest.Battery_OptionWithoutValueIsNamed;
begin
  { the last word is unknown, so a driver that takes the option for the value still runs nothing }
  for var Arguments: string in ['run --own-station --plan-only x', '--list --own-station --exclude x'] do
  begin
    var R: TDLProcResult:= RunDLBattery(Arguments.Split([' ']), '', LIMIT_MS);
    Assert.AreNotEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(R.Both.Contains('--own-station needs a value'), Arguments + ': ' + R.Both);
  end;
end;

{ Starts a copy of battery.bat beside a stand-in builder and a stand-in driver. True = the builder ran. }
function TDLV300TailsBTest.RunBatteryCopy(const pArguments: string): Boolean;
begin
  var Marker: string:= TPath.Combine(FWork, 'built.txt');
  Winapi.Windows.DeleteFile(PChar(Marker));
  var R: TDLProcResult:= TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TPath.Combine(FWork, 'battery.bat') + ' ' + pArguments], FWork, LIMIT_MS);
  Assert.IsTrue(R.Both.Contains(STUB_SAYS), 'the driver did not start; ' + R.Both);
  Result:= TFile.Exists(Marker);
end;

procedure TDLV300TailsBTest.Battery_NoBuildBuildsNothing;
begin
  TFile.Copy(TDLPaths.Repo('tests\battery.bat'), TPath.Combine(FWork, 'battery.bat'));
  Put('dltester\battery\build_dlbattery.bat', '@echo built> "' + TPath.Combine(FWork, 'built.txt') + '"~@exit /b 0~'); // as the real one: its own exit code
  var Driver: string:= TPath.Combine(FWork, 'dltester\battery\Win64\Debug\DLBattery.exe');
  TDirectory.CreateDirectory(ExtractFileDir(Driver));
  TFile.Copy(TPath.Combine(TDLPaths.ExeDir, 'stub-engine.exe'), Driver);
  Assert.IsTrue(RunBatteryCopy('run'), 'control: it builds without the option');
  Assert.IsFalse(RunBatteryCopy('run --no-build'), 'it built although --no-build stood there');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300TailsBTest);

end.
