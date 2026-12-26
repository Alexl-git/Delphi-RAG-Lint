unit DLT.T4ds7.OutlineNamesake;

/// <summary>Twin of run_v166_TAILS_outline_namesake.ps1: outline --file of a path that is not in the DB must not answer from the indexed file of the same unit name: it outlines the file itself (B's line numbers), prints one stderr note, writes only its own throw-away temp DB (deleted again) and leaves the indexed a.sqlite* byte-identical; controls: an indexed path makes no temp DB, and a real index of a changed A does change the hash.</summary>
/// <remarks>The runner prints no per-check line (a failures list); the twin has one test per failure condition (11). TEMP / TMP are redirected to a private folder for the outline runs (saved and restored) and watched with ReadDirectoryChangesW on a worker thread in place of the runner's FileSystemWatcher. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_TAILS_outline_namesake.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7OutlineNamesakeTest = class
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
    procedure T1OutlineNamesakeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Process,
  DLT.T3s1.Common,
  System.SyncObjs,
  System.Generics.Collections,
  System.Hash,
  System.RegularExpressions,
  Winapi.Windows;

type
  /// <summary>Watches one folder for created file names (ReadDirectoryChangesW on a worker thread): the twin of the runner's FileSystemWatcher.</summary>
  TNameWatcher = class(TThread)
  strict private
    FDir: THandle;
    FLock: TCriticalSection;
    FNames: TStringList;
  protected
    procedure Execute; override;
  public
    /// <summary>Opens the folder and starts watching.</summary>
    /// <param name="pDir">The folder.</param>
    constructor Create(const pDir: string);
    /// <summary>Stops the thread and frees the handle.</summary>
    destructor Destroy; override;
    /// <summary>Returns the names created since the last call and forgets them.</summary>
    /// <returns>The created names.</returns>
    function Seen: TArray<string>;
  end;

  TNotifyRec = record
    NextEntryOffset: DWORD;
    Action: DWORD;
    FileNameLength: DWORD;
    FileName: array[0..0] of WideChar;
  end;
  PNotifyRec = ^TNotifyRec;

constructor TNameWatcher.Create(const pDir: string);
begin
  FLock:= TCriticalSection.Create;
  FNames:= TStringList.Create;
  FDir:= CreateFile(PChar(pDir), FILE_LIST_DIRECTORY, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  inherited Create(False);
end;

destructor TNameWatcher.Destroy;
begin
  Terminate;
  CancelIoEx(FDir, nil);
  WaitFor;
  CloseHandle(FDir);
  FNames.Free;
  FLock.Free;
  inherited;
end;

procedure TNameWatcher.Execute;  // dl:ok exception-escapes-thread@4c85 -- REVIEWED 2026-12-06 DTEST4D: watcher thread only reads a directory handle; a failure ends the watch and the positive control of the twin goes red
const
  CBuf = 65536;
  CActionAdded = 1;
var
  Buf: array[0..CBuf - 1] of Byte;
  Ret: DWORD;
begin
  while not Terminated do
  begin
    if not ReadDirectoryChangesW(FDir, @Buf, CBuf, False, FILE_NOTIFY_CHANGE_FILE_NAME, @Ret, nil, nil) or (Ret = 0) then
      Break;
    var P: PByte:= @Buf;
    while True do
    begin
      var N: PNotifyRec:= PNotifyRec(P);
      if N.Action = CActionAdded then
      begin
        var Nm: string;
        SetString(Nm, PWideChar(@N.FileName), N.FileNameLength div SizeOf(WideChar));
        FLock.Enter;
        try
          FNames.Add(Nm);
        finally
          FLock.Leave;
        end;
      end;
      if N.NextEntryOffset = 0 then
        Break;
      Inc(P, N.NextEntryOffset);
    end;
  end;
end;

function TNameWatcher.Seen: TArray<string>;
begin
  FLock.Enter;
  try
    Result:= FNames.ToStringArray;
    FNames.Clear;
  finally
    FLock.Leave;
  end;
end;

function DbState(const pDir: string): string;
begin
  Result:= '';
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, 'a.sqlite*');
  TArray.Sort<string>(Files);
  for var F: string in Files do
    Result:= Result + (if Result = '' then '' else ';') + ExtractFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F);
end;

function RunOutline(pFx: TC4Fx; const pTmp, pFile, pDb: string): TDLProcResult;
begin
  var OldTemp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok the runner redirects TEMP / TMP to its own folder for the outline run and restores them; this saves the run-root redirect for that restore
  var OldTmp: string:= GetEnvironmentVariable('TMP');  // dl-hyg:ok same save / restore of the run-root redirect
  SetEnvironmentVariable('TEMP', PChar(pTmp));
  SetEnvironmentVariable('TMP', PChar(pTmp));
  try
    Result:= TT3.Go(pFx, ['outline', '--file', pFile, '--db', pDb]);
  finally
    SetEnvironmentVariable('TEMP', PChar(OldTemp));
    SetEnvironmentVariable('TMP', PChar(OldTmp));
  end;
end;

procedure TDLT4ds7OutlineNamesakeTest.SetupFixture;
const
  CSrc = 'unit Alpha;'#13#10#13#10'interface'#13#10#13#10'procedure OrigOne;'#13#10#13#10'implementation'#13#10#13#10'procedure OrigOne;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7outline');
  try
    var A: string:= Fx.P('A');
    var B: string:= Fx.P('B');
    var Db: string:= Fx.P('a.sqlite');
    var SrcB: string:= CSrc.Replace('procedure OrigOne;'#13#10#13#10'implementation', 'procedure OrigOne;'#13#10'procedure AddedTwo;'#13#10#13#10'implementation').Replace('end;'#13#10#13#10'end.', 'end;'#13#10#13#10'procedure AddedTwo;'#13#10'begin'#13#10'end;'#13#10#13#10'end.');
    Fx.Put('A\Alpha.pas', CSrc);
    Fx.Put('B\Alpha.pas', SrcB);
    TT3.Go(Fx, ['index', A, '--db', Db]);
    var Tmp: string:= Fx.P('tmp');
    TDirectory.CreateDirectory(Tmp);
    var Watch: TNameWatcher:= TNameWatcher.Create(Tmp);
    try
      Sleep(300);  // dl:ok large-magic-number@2f1c, magic-literal@2f1c -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
      var Db0: string:= DbState(Fx.Work);
      var Ra: TDLProcResult:= RunOutline(Fx, Tmp, A + '\Alpha.pas', Db);
      FRec.Add('control: A outline lists OrigOne', Ra.StdOut.Contains('OrigOne'), Ra.StdOut);
      FRec.Add('control: A outline does not list AddedTwo', not Ra.StdOut.Contains('AddedTwo'), Ra.StdOut);
      FRec.Add('control: no note printed for an indexed path', not Ra.StdErr.Contains('path not in DB'), Ra.StdErr);
      Sleep(1000);  // dl:ok magic-literal@500a -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
      var SeenA: TArray<string>:= Watch.Seen;
      { 2.8: the engine keeps its answer in a .tmp file until it is complete; the check is about databases }
    var MadeDb: Boolean:= False;
    for var F: string in SeenA do MadeDb:= MadeDb or F.Contains('.sqlite');
    FRec.Add('control: outline of an indexed path made no temp DB', not MadeDb, string.Join(', ', SeenA));
      var Rb: TDLProcResult:= RunOutline(Fx, Tmp, B + '\Alpha.pas', Db);
      FRec.Add('B outline lists the added routine AddedTwo', Rb.StdOut.Contains('AddedTwo'), Rb.StdOut);
      FRec.Add('B outline: AddedTwo at B''s lines (6, impl 14-16)', TRegEx.IsMatch(Rb.StdOut, '(?m)^procedure\s+Alpha\.AddedTwo\s+6\s+\[impl 14-16\]'), Rb.StdOut);
      FRec.Add('B outline prints the stderr note', TRegEx.IsMatch(Rb.StdErr, 'path not in DB: .*B[\\]Alpha\.pas \(indexed namesake: .*A[\\]Alpha\.pas\) -- outlined from the file'), Rb.StdErr);
      Sleep(1000);  // dl:ok magic-literal@500a -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
      var SeenB: TArray<string>:= Watch.Seen;
      var Found: Boolean:= False;
      for var N: string in SeenB do
        if TRegEx.IsMatch(N, '^dl-outline-\d+\.sqlite$') then
          Found:= True;
      FRec.Add('positive control: the watcher saw dl-outline-<pid>.sqlite in the private TEMP during outline B', Found, 'saw: ' + string.Join(', ', SeenB));
      var Left: string:= '';
      for var F: string in TDirectory.GetFiles(Tmp, 'dl-outline-*') do
        Left:= Left + ExtractFileName(F) + ' ';
      FRec.Add('outline B left no temp DB behind', Left = '', Left);
      var Db1: string:= DbState(Fx.Work);
      FRec.Add('the --db is unchanged under outline', Db1 = Db0, 'before: ' + Db0 + '; after: ' + Db1);
      Fx.Put('A\Alpha.pas', SrcB);
      TT3.Go(Fx, ['index', A, '--db', Db]);
      FRec.Add('positive control: an index of a changed A changes the a.sqlite* hash', DbState(Fx.Work) <> Db1, 'an index of a changed A left every a.sqlite* hash unchanged (the hash check cannot see a write)');
    finally
      Watch.Free;
    end;
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7OutlineNamesakeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7OutlineNamesakeTest.T1OutlineNamesakeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutlineNamesakeCheck', [
    'control: A outline lists OrigOne',
    'control: A outline does not list AddedTwo',
    'control: no note printed for an indexed path',
    'control: outline of an indexed path made no temp DB',
    'B outline lists the added routine AddedTwo',
    'B outline: AddedTwo at B''s lines (6, impl 14-16)',
    'B outline prints the stderr note',
    'positive control: the watcher saw dl-outline-<pid>.sqlite in the private TEMP during outline B',
    'outline B left no temp DB behind',
    'the --db is unchanged under outline',
    'positive control: an index of a changed A changes the a.sqlite* hash']);
  TDUnitX.RegisterTestFixture(TDLT4ds7OutlineNamesakeTest);

end.