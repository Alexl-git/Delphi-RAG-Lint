unit DLT.V270console27.Requests;

/// <summary>Starting dl-console from another program: --file at the cursor, a second start that uses the open window, the offer to
/// refresh when the index has changed, and the choice of the editor.</summary>
/// <remarks>Every window opens on a desktop of its own, so the hand-over never meets a console the user has open.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Pure cases, no window.</summary>
  [TestFixture]
  [Category('v270console27')]
  TDLTV270Console27RequestTest = class
  public
    /// <summary>The switches are read; a relative file is taken from the current folder.</summary>
    [Test] procedure Request_FromSwitches;
    /// <summary>What an old IDE passes as the word may be anything; only an identifier is kept.</summary>
    [Test] procedure Request_WordMustBeAnIdentifier;
    /// <summary>A plain start, also with a project, asks for nothing and so opens a window of its own.</summary>
    [Test] procedure Request_PlainStartIsNone;
    /// <summary>A request comes out of the message as it went in, with blanks and quotes.</summary>
    [Test] procedure Message_RoundTrip;
    /// <summary>A foreign, odd or empty message is no request.</summary>
    [Test] procedure Message_ForeignIsRefused;
    /// <summary>Writing rows changes the stamp of an index, reading does not.</summary>
    [Test] procedure Stamp_ChangesWithTheFile;
    /// <summary>The Windows default is always the first editor; no other is listed without its program.</summary>
    [Test] procedure Editors_DefaultFirst;
    /// <summary>The placeholders are filled; in a link a blank is %20 and a plus stays a plus.</summary>
    [Test] procedure Editors_Placeholders;
  end;

  /// <summary>The launched console.</summary>
  [TestFixture]
  [Category('v270console27')]
  TDLTV270Console27HandoverTest = class
  strict private
    FWork: string;
    FExe: string;
    function Scratch(const pFile: string): string;
    function Args(const pName: string; const pMore: TArray<string>): TArray<string>;
    procedure Index;
    procedure SecondStart(const pMore: TArray<string>; pTaken: Boolean);
  public
    /// <summary>Builds the console and a small indexed project in a folder with a blank.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>--file with a line and no project: the project is found, the routine at the line is shown.</summary>
    [Test] procedure Gui_FileFindsItsProject;
    /// <summary>A second start shows its place in the open window and ends; a command that writes is refused there too.</summary>
    [Test] procedure Gui_SecondStartUsesTheOpenWindow;
    /// <summary>The mark that finds an open window is gone with the window, so starts do not fill the global atom table.</summary>
    /// <remarks>The table is shared by all testers of the logon session: a mark that a killed console left there is removed first, and one of a console that
    /// runs in another tester is waited for.</remarks>
    [Test] procedure Gui_LeavesNoAtom;
    /// <summary>A message with a command that writes, with a broken length or with garbage starts no process, and the window goes on.</summary>
    [Test] procedure Gui_BadMessagesRunNothing;
    /// <summary>--new-window opens a second one.</summary>
    [Test] procedure Gui_NewWindow;
    /// <summary>A changed index is offered, not loaded; Refresh shows it and the offer goes.</summary>
    [Test] procedure Gui_ChangedIndexIsOffered;
    /// <summary>The editor chosen on the Settings page is there again after a restart.</summary>
    [Test] procedure Gui_EditorIsRemembered;
  end;

implementation

uses
  System.Diagnostics,
  System.IOUtils,
  System.SysUtils,
  Winapi.Messages,
  Winapi.TlHelp32,
  Winapi.Windows,
  DLT.GuiDriver,
  DLT.GuiStop,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.T4e10.Common,
  DLT.Temp,
  DRagLint.Console.Editors,
  DRagLint.Console.Handover,
  DRagLint.Console.IndexWatch,
  DRagLint.Console.OpenAt;

const
  DB_FILE = '_D-RAG\Small.sqlite';
  READY = 'uSmall.pas: ready';
  START_MS = 30000;
  QUIET_MS = 4000;
  WATCH_MS = 1500;
  TOO_LONG = 40000;       { characters; a message holds 64 KB }
  GARBAGE_CHARS = 2000;
  SCATTER = 40503;        { any odd number: spreads the characters over the whole range }
  STEP_MS = 100;
  CALL_LINE = '13';     { Move, inside TShape.Draw }
  UNIT_TEXT = 'unit uSmall;'#13#10'interface'#13#10'uses SysUtils;'#13#10'type'#13#10'  TShape = class'#13#10'    procedure Draw;'#13#10
    + '    procedure Move;'#13#10'  end;'#13#10'procedure SmallHello;'#13#10'implementation'#13#10'procedure TShape.Draw;'#13#10'begin'#13#10
    + '  Move;'#13#10'end;'#13#10'procedure TShape.Move;'#13#10'begin'#13#10'end;'#13#10'procedure SmallHello;'#13#10'begin'#13#10'end;'#13#10;

function WaitFor(const pCondition: TFunc<Boolean>; pMs: Cardinal = START_MS): Boolean;
var
  Until_: UInt64;
begin
  Until_ := GetTickCount64 + pMs;
  repeat
    if pCondition() then
      Exit(True);
    Sleep(STEP_MS);
  until GetTickCount64 > Until_;
  Result := False;
end;

function Data(const pText: string; pId: NativeUInt): TCopyDataStruct;
begin
  Result.dwData := pId;
  Result.cbData := Length(pText) * SizeOf(Char);
  Result.lpData := PChar(pText);
end;

function FindMarked(pWindow: HWND; pFound: LPARAM): BOOL; stdcall;
begin
  Result := GetProp(pWindow, WINDOW_MARK) = 0;
  if not Result then
    PHandle(pFound)^ := pWindow;
end;

{ Sends a message as another program would, past the checks of the sending side. 1 = the window took it. }
function Send(const pData: TCopyDataStruct): NativeUInt;
var
  Window: HWND;
begin
  Window := 0;
  EnumWindows(@FindMarked, LPARAM(@Window));
  Assert.AreNotEqual<HWND>(0, Window, 'the open window');
  Result := 0;
  Assert.IsTrue(SendMessageTimeout(Window, WM_COPYDATA, 0, LPARAM(@pData), SMTO_ABORTIFHUNG, START_MS, @Result) <> 0, 'the window answers');
end;

{ Whether the program starts a process within the time. }
function StartsAChild(pApp: TDLGuiApp): Boolean;
var
  Until_: UInt64;
begin
  Until_ := GetTickCount64 + WATCH_MS;
  repeat
    Result := pApp.ChildCount > 0;
  until Result or (GetTickCount64 > Until_);
end;

procedure RefusesAll(const pApp: TDLGuiApp; const pData: TCopyDataStruct; const pWhat, pStatus: string);
begin
  Assert.AreEqual<NativeUInt>(0, Send(pData), pWhat + ': not taken');
  Assert.IsFalse(StartsAChild(pApp), pWhat + ': a process was started');
  Assert.AreEqual(pStatus, pApp.Text('lblStatus'), pWhat + ': the window shows what it showed');
end;

{ How many names of the mark stand in the global atom table of this station. }
const
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;  { not in Winapi.Windows }

function QueryFullProcessImageName(pProcess: THandle; pFlags: DWORD; pPath: PChar; var pSize: DWORD): BOOL; stdcall;
  external kernel32 name 'QueryFullProcessImageNameW';

{ The program file of a DL Console that runs now, of this or another test run; '' when there is none. }
function RunningConsole(const pOwnExe: string): string;
var
  Snap, Process: THandle;
  E: TProcessEntry32;
  Path: array[0..MAX_PATH] of Char;
  Size: DWORD;
begin
  Result := '';
  Snap := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  try
    E.dwSize := SizeOf(E);
    if Process32First(Snap, E) then
      repeat
        if not SameText(E.szExeFile, ExtractFileName(pOwnExe)) then
          Continue;
        Process := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, E.th32ProcessID);
        if Process = 0 then
          Exit(E.szExeFile);
        try
          Size := Length(Path);
          if QueryFullProcessImageName(Process, 0, Path, Size) then
            Exit(Path);
          Exit(E.szExeFile);
        finally
          CloseHandle(Process);
        end;
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

function Marks: Integer;
var
  Name: string;
begin
  Result := 0;
  for Name in TDLGuiStop.AtomNames do
    if Name.Contains(WINDOW_MARK) then
      Inc(Result);
end;

{ Waits until the shared atom table has no mark. One that a killed console left there is removed as soon as no console runs; it would stay until the
  user signs out, and every later test run in this station would be red without a fault of the console. }
function NoMarkLeft(const pOwnExe: string): Boolean;
const
  OTHERS_MS = 300_000; // a test with a console of another tester is done by then
begin
  var Watch: TStopwatch := TStopwatch.StartNew;
  repeat
    Result := (Marks = 0) or ((RunningConsole(pOwnExe) = '') and TDLGuiStop.DropName(WINDOW_MARK));
    if not Result then
      Sleep(MSecsPerSec);
  until Result or (Watch.ElapsedMilliseconds > OTHERS_MS);
end;

{ TDLTV270Console27RequestTest }

procedure TDLTV270Console27RequestTest.Request_FromSwitches;
var
  R: TDLRequest;
begin
  R := RequestFrom(['--engine', 'e.exe', '--file', 'sub\U.pas', '--line', '12', '--column', '3', '--word', 'Draw', '--show', 'query --name X']);
  Assert.AreEqual(TPath.GetFullPath('sub\U.pas'), R.FileName);
  Assert.AreEqual(12, R.Line);
  Assert.AreEqual(3, R.Column);
  Assert.AreEqual('Draw', R.Word);
  Assert.AreEqual('query --name X', R.Show);
  Assert.IsTrue(R.Any);
end;

procedure TDLTV270Console27RequestTest.Request_WordMustBeAnIdentifier;
begin
  Assert.AreEqual('', RequestFrom(['--file', 'U.pas', '--word', ':=']).Word);
  Assert.AreEqual('', RequestFrom(['--file', 'U.pas', '--word', '']).Word);
  Assert.AreEqual('TShape', RequestFrom(['--file', 'U.pas', '--word', 'TShape']).Word, 'positive control');
end;

procedure TDLTV270Console27RequestTest.Request_PlainStartIsNone;
begin
  Assert.IsFalse(RequestFrom([]).Any);
  Assert.IsFalse(RequestFrom(['--project', 'P.dproj']).Any);
end;

procedure TDLTV270Console27RequestTest.Message_RoundTrip;
var
  Sent, Got: TDLRequest;
  Text: string;
begin
  Sent := RequestFrom(['--project', 'C:\a b\P.dproj', '--file', 'C:\a b\U.pas', '--line', '7', '--show', 'query --text "a b"']);
  Text := PackRequest(Sent);
  Assert.IsTrue(UnpackRequest(Data(Text, HANDOVER_ID), Got));
  Assert.AreEqual(Sent.Project, Got.Project);
  Assert.AreEqual(Sent.FileName, Got.FileName);
  Assert.AreEqual(7, Got.Line);
  Assert.AreEqual('query --text "a b"', Got.Show);
end;

procedure TDLTV270Console27RequestTest.Message_ForeignIsRefused;
var
  Got: TDLRequest;
  Text: string;
  Half: TCopyDataStruct;
begin
  Text := PackRequest(RequestFrom(['--file', 'C:\U.pas']));
  Assert.IsFalse(UnpackRequest(Data(Text, HANDOVER_ID + 1), Got), 'another message');
  Half := Data(Text, HANDOVER_ID);
  Dec(Half.cbData);
  Assert.IsFalse(UnpackRequest(Half, Got), 'half a character');
  Assert.IsFalse(UnpackRequest(Data(StringOfChar('x', TOO_LONG), HANDOVER_ID), Got), 'more than 64 KB');
  Assert.IsFalse(UnpackRequest(Data('', HANDOVER_ID), Got), 'nothing asked');
end;

procedure TDLTV270Console27RequestTest.Stamp_ChangesWithTheFile;
var
  Db, Before: string;
begin
  Db := TPath.Combine(TDLTemp.NewTestDir('V270Console27', 'stamp'), 'x.sqlite');
  TFile.WriteAllText(Db, 'a');
  Before := IndexStamp(Db);
  TFile.WriteAllText(Db + '-wal', '');
  Assert.AreEqual(Before, IndexStamp(Db), 'an empty log is what a reader leaves');
  TFile.WriteAllText(Db + '-wal', 'rows');
  Assert.AreNotEqual(Before, IndexStamp(Db));
end;

procedure TDLTV270Console27RequestTest.Editors_DefaultFirst;
var
  All: TArray<TDLEditor>;
  I: Integer;
begin
  Assert.IsTrue(Length(InstalledEditors('')) > 0, 'no engine was found');
  All := InstalledEditors('C:\no such folder\drag-lint.exe');
  Assert.AreEqual('', All[0].Command, 'the program Windows opens the file with');
  for I := 1 to High(All) do
  begin
    Assert.IsTrue(All[I].Command.Contains('{file'), All[I].Name);
    Assert.IsTrue(TFile.Exists(All[I].Command.Split(['"'], TStringSplitOptions.ExcludeEmpty)[0]), All[I].Command);
    Assert.IsFalse(All[I].Command.Contains('drag-lint-open'), 'not beside this engine');
  end;
end;

procedure TDLTV270Console27RequestTest.Editors_Placeholders;
begin
  Assert.AreEqual('e.exe -g "C:\a b\U.pas:7"', EditorCommandLine('e.exe -g "{file}:{LINE}"', 'C:\a b\U.pas', 7));
  Assert.AreEqual('o "draglint://open?file=C%3A%5Ca%20b%5Cc%2B%2B%5CU.pas&line=7"',
    EditorCommandLine('o "draglint://open?file={fileurl}&line={line}"', 'C:\a b\c++\U.pas', 7));
end;

{ TDLTV270Console27HandoverTest }
function TDLTV270Console27HandoverTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

procedure TDLTV270Console27HandoverTest.Index;
var
  R: TDLProcResult;
begin
  R := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Scratch('Small.dpr'), '--db', Scratch(DB_FILE)], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLTV270Console27HandoverTest.SetupFixture;
begin
  FExe := DlConsoleExe;
  FWork := TPath.Combine(TDLTemp.NewTestDir('V270Console27', 'hand'), 'a b');
  TDirectory.CreateDirectory(FWork);
  TFile.WriteAllText(Scratch('Small.dpr'), 'program Small;'#13#10'uses uSmall in ''uSmall.pas'';'#13#10'begin'#13#10'  SmallHello;'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uSmall.pas'), UNIT_TEXT + 'end.'#13#10);
  Index;
end;

function TDLTV270Console27HandoverTest.Args(const pName: string; const pMore: TArray<string>): TArray<string>;
begin
  Result := ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch(pName + '.json'), '--open-log', Scratch(pName + '.log')] + pMore;
end;

{ Starts the console once more on the same desktop. Taken = it ends by itself, with exit code 0. }
procedure TDLTV270Console27HandoverTest.SecondStart(const pMore: TArray<string>; pTaken: Boolean);  // dl:ok boolean-flag-parameter@b649 -- REVIEWED 2026-12-25 CONSOLE27: the outcome the test expects, not a mode
var
  Second: TT4e10Bg;
begin
  Second := TT4e10Bg.CreateOn(TDLGuiStop.ThreadDesktop, FExe, Args('second', pMore), FWork, Scratch('second.txt'));
  try
    if pTaken then
    begin
      Assert.IsTrue(Second.WaitFor(START_MS), 'the second start ends');
      Assert.AreEqual(0, Second.ExitCode);
    end
    else
      Assert.IsFalse(Second.WaitFor(QUIET_MS), 'the second start keeps its own window');
  finally
    Second.Kill;
    Second.Free;
  end;
end;

procedure TDLTV270Console27HandoverTest.Gui_FileFindsItsProject;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, Args('file', ['--file', Scratch('uSmall.pas'), '--line', CALL_LINE]));
      try
        Assert.IsTrue(App.WaitText('lblStatus', READY), App.Text('lblStatus'));
        Assert.IsTrue(App.Shown('pnlFile'), 'the Current file tab is in front');
        Assert.AreEqual('uSmall.TShape.Draw', App.Text('edtFileSymbol'), 'the routine around the line');
        Assert.IsTrue(App.ViewCount('lvFileStructure') > 1, 'the index beside the project was found');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV270Console27HandoverTest.Gui_SecondStartUsesTheOpenWindow;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, Args('open', ['--project', Scratch('Small.dpr')]));
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        SecondStart(['--file', Scratch('uSmall.pas'), '--line', CALL_LINE, '--word', 'Move'], True);
        Assert.IsTrue(App.WaitText('lblStatus', READY), App.Text('lblStatus'));
        Assert.IsTrue(App.Shown('pnlFile'));
        Assert.AreEqual('uSmall.TShape.Move', App.Text('edtFileSymbol'), 'the word at the cursor');
        SecondStart(['--show', 'index --project Small.dpr --db x.sqlite'], True);
        Assert.IsTrue(App.WaitText('lblStatus', 'not run'), App.Text('lblStatus'));
        Assert.IsFalse(TFile.Exists(Scratch('x.sqlite')), 'a command that writes is not run');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV270Console27HandoverTest.Gui_LeavesNoAtom;
var
  App: TDLGuiApp;
begin
  { Windows gives all test runs of one logon the same station of their own, so they share one atom table }
  if not TDLGuiStop.Interactive then
    Assert.AreNotEqual(0, Integer(GlobalAddAtom(WINDOW_MARK)), 'planted: the mark of a console that was killed');
  if not NoMarkLeft(FExe) then
    Assert.Pass('SKIP: the mark in this station can belong to a DL Console of another test run: ' + RunningConsole(FExe));
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, Args('atom', []));
      try
        Assert.AreEqual(1, Marks, 'positive control: the open window is marked');
      finally
        App.Free;
      end;
      if not WaitFor(function: Boolean begin Result := Marks = 0; end) then
      begin
        var Other: string := RunningConsole(FExe);
        if Other <> '' then
          Assert.Pass('SKIP: a DL Console of another test run was started meanwhile: ' + Other);
        Assert.Fail('the mark is still there after the end');
      end;
    end);
end;

procedure TDLTV270Console27HandoverTest.Gui_BadMessagesRunNothing;
const
  TAKEN = 1;
  WRITERS: array[0..5] of string = ('index --project Small.dpr --db x.sqlite', 'lint-all --fix', 'allow uSmall.pas --fix-line 1 --fix-rule r --apply',
    'query --name Draw --output x.txt', 'drag-lint.exe index .', 'cmd.exe /c index .');
var
  App: TDLGuiApp;
  Text, Opened, Before: string;
  Broken: TCopyDataStruct;

begin
  Before := TFile.ReadAllText(Scratch('uSmall.pas'));
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, Args('bad', ['--project', Scratch('Small.dpr')]));
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitNoChildren, 'idle');
        Opened := App.Text('lblStatus');

        Text := PackRequest(RequestFrom(['--show', 'info']));
        Broken := Data(Text, HANDOVER_ID);
        Dec(Broken.cbData);
        RefusesAll(App, Broken, 'half a character', Opened);
        Broken.cbData := 0;
        RefusesAll(App, Broken, 'length 0', Opened);
        RefusesAll(App, Data(Text.Substring(0, Text.IndexOf(#0'info')), HANDOVER_ID), 'cut before the command', Opened);
        RefusesAll(App, Data(Text + StringOfChar(' ', TOO_LONG), HANDOVER_ID), 'more than 64 KB', Opened);
        RefusesAll(App, Data(Text, HANDOVER_ID + 1), 'another message', Opened);
        RefusesAll(App, Data(string.Join(#0, ['--engine', 'cmd.exe', '--open-with', 'cmd.exe', '--state', 'x.json']), HANDOVER_ID), 'switches of a start', Opened);
        SetLength(Text, GARBAGE_CHARS);
        for var I: Integer := 1 to Length(Text) do
          Text[I] := Char((I * SCATTER) and $FFFF);
        RefusesAll(App, Data(Text, HANDOVER_ID), 'garbage', Opened);

        for var Command: string in WRITERS do
        begin
          Assert.AreEqual<NativeUInt>(TAKEN, Send(Data(PackRequest(RequestFrom(['--show', Command])), HANDOVER_ID)), Command);
          Assert.IsFalse(StartsAChild(App), Command + ': a process was started');
          Assert.IsTrue(App.WaitText('lblStatus', 'not run'), Command + ': ' + App.Text('lblStatus'));
        end;
        Assert.IsFalse(TFile.Exists(Scratch('x.sqlite')) or TFile.Exists(Scratch('x.txt')), 'no file was written');
        Assert.AreEqual(Before, TFile.ReadAllText(Scratch('uSmall.pas')));

        Assert.AreEqual<NativeUInt>(TAKEN, Send(Data(PackRequest(RequestFrom(['--show', 'info'])), HANDOVER_ID)));
        Assert.IsTrue(StartsAChild(App), 'positive control: a command that reads does run, and the watch sees it');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV270Console27HandoverTest.Gui_NewWindow;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, Args('one', ['--project', Scratch('Small.dpr')]));
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        SecondStart(['--new-window', '--file', Scratch('uSmall.pas')], False);
        Assert.IsTrue(App.Text('lblStatus').Contains('project opened'), 'the open window was left alone');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV270Console27HandoverTest.Gui_ChangedIndexIsOffered;
var
  App: TDLGuiApp;
  Rows: Integer;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, Args('watch', ['--project', Scratch('Small.dpr'), '--file', Scratch('uSmall.pas')]));
      try
        Assert.IsTrue(App.WaitText('lblStatus', READY), App.Text('lblStatus'));
        Rows := App.ViewCount('lvFileStructure');
        Sleep(QUIET_MS);
        Assert.IsFalse(App.Shown('btnRefreshShown'), 'reading the index offers nothing');
        TFile.WriteAllText(Scratch('uSmall.pas'), UNIT_TEXT + 'procedure Added; begin end;'#13#10'end.'#13#10);
        Index;
        Assert.IsTrue(WaitFor(function: Boolean begin Result := App.Shown('btnRefreshShown'); end), 'the change is offered');
        Assert.AreEqual(Rows, App.ViewCount('lvFileStructure'), 'nothing was loaded by itself');
        App.Click('btnRefreshShown');
        Assert.IsTrue(WaitFor(function: Boolean begin Result := App.ViewCount('lvFileStructure') = Rows + 1; end), 'the new routine is shown');
        Sleep(QUIET_MS);
        Assert.IsFalse(App.Shown('btnRefreshShown'), 'the refresh does not offer itself again');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV270Console27HandoverTest.Gui_EditorIsRemembered;
var
  App: TDLGuiApp;
  Chosen: string;
begin
  Chosen := InstalledEditors(TDLPaths.EngineExe)[0].Name;
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      TFile.WriteAllText(Scratch('editor.json'), '{ "editor": "C:\\my editor.exe \"{file}\" {line}" }');
      App := TDLGuiApp.Create(FExe, Args('editor', []));
      try
        Assert.Contains(App.Text('cboEditor'), 'my editor.exe', 'a command of the user stays');
        App.SelectCombo('cboEditor', Chosen);
      finally
        App.Free;
      end;
      Assert.IsFalse(TFile.ReadAllText(Scratch('editor.json')).Contains('my editor.exe'), 'saved at once');
      App := TDLGuiApp.Create(FExe, Args('editor', []));
      try
        Assert.AreEqual(Chosen, App.Text('cboEditor'));
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Console27RequestTest);
  TDUnitX.RegisterTestFixture(TDLTV270Console27HandoverTest);

end.
