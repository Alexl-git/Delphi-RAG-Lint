unit DLT.V312msg.BadDlls;

/// <summary>drag-lint.exe beside a DLL that is damaged, missing, built for the other bitness or of another version: a sentence on stderr and
/// exit code 10, never a box of Windows that waits for the user.</summary>
/// <remarks>Each test runs in a window station of its own, so a box that does come is on nobody's screen, and starts the engine as a console
/// window does: with the default error mode. A box shows itself twice: the engine does not end in time, and the event log of Windows has an
/// entry (System, Application Popup) that names the file. The folder of the engine is a copy. Category v312msg.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>One DLL of the engine at a time is replaced.</summary>
  [TestFixture]
  [Category('v312msg')]
  TDLTV312msgBadDllsTest = class
  strict private
    FDir: string;
    procedure PutDll(const pDll, pState: string);
    function Start(const pArgs: TArray<string>): TDLProcResult;
    function Boxes: string;
  public
    /// <summary>Makes a folder with the engine, its DLLs and an own manifest.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The message names the file and what is wrong with it.</summary>
    /// <param name="pDll">The DLL that is replaced.</param>
    /// <param name="pState">missing, text (no DLL), cut (its first half), foreign (the other bitness) or other (another DLL under this name).</param>
    /// <param name="pSaid">What the message says about it; %d stands for the bitness the engine under test does not have.</param>
    [Test]
    [TestCase('tree-sitter missing', 'tree-sitter.dll,missing,is missing')]
    [TestCase('tree-sitter text', 'tree-sitter.dll,text,is damaged')]
    [TestCase('tree-sitter cut', 'tree-sitter.dll,cut,is damaged')]
    [TestCase('tree-sitter foreign', 'tree-sitter.dll,foreign,is for %d-bit programs')]
    [TestCase('tree-sitter other', 'tree-sitter.dll,other,is of another version')]
    [TestCase('tree-sitter-delphi13 text', 'tree-sitter-delphi13.dll,text,is damaged')]
    [TestCase('tree-sitter-dfm missing', 'tree-sitter-dfm.dll,missing,is missing')]
    [TestCase('sqlite3 text', 'sqlite3.dll,text,is damaged')]
    [TestCase('sqlite3 missing', 'sqlite3.dll,missing,is missing')]
    [TestCase('sqlite3 foreign', 'sqlite3.dll,foreign,is for %d-bit programs')]
    procedure Command_SaysWhichDll(const pDll, pState, pSaid: string);
    /// <summary>The two servers end the same way; nothing but the protocol goes to stdout.</summary>
    /// <param name="pVerb">lsp or serve (the MCP server).</param>
    [Test]
    [TestCase('lsp', 'lsp')]
    [TestCase('serve', 'serve')]
    procedure Server_SaysWhichDll(const pVerb: string);
    /// <summary>Control: the same folder with its own DLLs answers; and the version is told even beside a damaged DLL.</summary>
    [Test] procedure Control_WholeFolderWorks;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  DLT.OwnStation,
  DLT.Companions,
  DLT.Paths,
  DLT.Temp;

const
  EXIT_DLL = 10;
  LIMIT_MS = 60_000; { a start takes under a second; a box would stand for ever }
  LOG_DELAY_MS = 1500; { the entry of the event log comes a moment after the box }
  ENGINE = 'drag-lint.exe';
  DLLS: array[0..3] of string = ('tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll', 'sqlite3.dll');
  CLASS_NAME = 'DLT.V312msg.BadDlls.TDLTV312msgBadDllsTest.';

procedure TDLTV312msgBadDllsTest.Setup;
begin
  FDir := TDLTemp.NewTestDir('v312msg', 'BadDlls');
  TDirectory.CreateDirectory(FDir);
  var Home: string := TPath.GetDirectoryName(TDLPaths.EngineExe);
  TFile.Copy(TDLPaths.EngineExe, TPath.Combine(FDir, ENGINE));
  for var Dll: string in DLLS do
    TFile.Copy(TPath.Combine(Home, Dll), TPath.Combine(FDir, Dll));
  TFile.WriteAllText(TPath.Combine(FDir, 'drag-lint.json'), '{ "isolated": true, "indexes": { "sections": [] } }');
end;

procedure TDLTV312msgBadDllsTest.TearDown;
begin
  TDLTemp.DeleteTree(FDir);
end;

procedure TDLTV312msgBadDllsTest.PutDll(const pDll, pState: string);
begin
  var Target: string := TPath.Combine(FDir, pDll);
  if pState = 'cut' then
  begin
    var Bytes: TBytes := TFile.ReadAllBytes(Target);
    TFile.WriteAllBytes(Target, Copy(Bytes, 0, Length(Bytes) div 2));
    Exit;
  end;
  TFile.Delete(Target);
  if pState = 'text' then
    TFile.WriteAllText(Target, 'not a DLL')
  else if pState = 'foreign' then
    TFile.Copy(TPath.Combine(if TDLCompanions.EngineIs32Bit then TDLPaths.ExeDir else TDLPaths.Repo('third_party\dll-win32'), pDll), Target)
  else if pState = 'other' then
    TFile.Copy(TPath.Combine(FDir, 'tree-sitter-dfm.dll'), Target);
end;

{ Default error mode, and no other copy of the DLLs on the PATH. }
function TDLTV312msgBadDllsTest.Start(const pArgs: TArray<string>): TDLProcResult;
begin
  var OldPath: string := GetEnvironmentVariable('PATH');
  var OldMode: UINT := SetErrorMode(0);
  SetEnvironmentVariable('PATH', PChar(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32')));
  try
    Result := TDLProcess.RunStdIn(TPath.Combine(FDir, ENGINE), pArgs, '', FDir, LIMIT_MS, True);
  finally
    SetEnvironmentVariable('PATH', PChar(OldPath));
    SetErrorMode(OldMode);
  end;
end;

{ What Windows showed about a file of the folder in the last minutes. }
function TDLTV312msgBadDllsTest.Boxes: string;
begin
  Sleep(LOG_DELAY_MS);
  var Log: TDLProcResult := TDLProcess.Run('wevtutil.exe', ['qe', 'System', '/f:text', '/rd:true', '/c:200',
    '/q:*[System[Provider[@Name=''Application Popup''] and TimeCreated[timediff(@SystemTime) <= 300000]]]']);
  Assert.AreEqual(0, Log.ExitCode, 'the event log can be read: ' + Log.Both);
  Result := '';
  for var Line: string in Log.StdOut.Split([#13, #10]) do
    if Line.ToLower.Contains(FDir.ToLower) then
      Result := Result + Line.Trim + ' ';
end;

procedure TDLTV312msgBadDllsTest.Command_SaysWhichDll(const pDll, pState, pSaid: string);
begin
  if TDLOwnStation.Delegated(CLASS_NAME + 'Command_SaysWhichDll.' + TPath.GetFileNameWithoutExtension(pDll) + ' ' + pState) then
    Exit;
  PutDll(pDll, pState);
  var R: TDLProcResult := Start(['rules', '--json']);
  Assert.IsFalse(R.TimedOut, 'it ends by itself (a box would hold it)');
  Assert.AreEqual(EXIT_DLL, R.ExitCode, R.Both);
  Assert.Contains(R.StdErr, pDll + ' ' + pSaid.Replace('%d', if TDLCompanions.EngineIs32Bit then '64' else '32'));
  Assert.Contains(R.StdErr, FDir, 'the message says where the file is');
  Assert.AreEqual('', R.StdOut, 'stdout stays empty: a reader waits for JSON there');
  Assert.AreEqual('', Boxes, 'no box of Windows');
end;

procedure TDLTV312msgBadDllsTest.Server_SaysWhichDll(const pVerb: string);
begin
  if TDLOwnStation.Delegated(CLASS_NAME + 'Server_SaysWhichDll.' + pVerb) then
    Exit;
  PutDll('tree-sitter-delphi13.dll', 'text');
  var R: TDLProcResult := Start([pVerb]);
  Assert.IsFalse(R.TimedOut, 'it ends by itself (a box would hold it)');
  Assert.AreEqual(EXIT_DLL, R.ExitCode, R.Both);
  Assert.Contains(R.StdErr, 'tree-sitter-delphi13.dll is damaged');
  Assert.AreEqual('', R.StdOut, 'stdout is for the protocol');
  Assert.AreEqual('', Boxes, 'no box of Windows');
end;

procedure TDLTV312msgBadDllsTest.Control_WholeFolderWorks;
begin
  if TDLOwnStation.Delegated(CLASS_NAME + 'Control_WholeFolderWorks') then
    Exit;
  var R: TDLProcResult := Start(['info']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.Both, FDir + '\tree-sitter-delphi13.dll', 'the grammar beside the engine is the one in use');
  PutDll('tree-sitter.dll', 'text');
  R := Start(['--version']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'drag-lint ');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312msgBadDllsTest);

end.
