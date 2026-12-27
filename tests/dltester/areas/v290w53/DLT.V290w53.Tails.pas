unit DLT.V290w53.Tails;

/// <summary>2.9 W5-3: faults the self-check of 2.9 left. The write queue of the plugin after a constructor that raised, the folder of a
/// chart with a long target, ambiguous-unit-reference on names no other unit sees, the words of `sql` without --query, and the
/// first exception behind a translated one.</summary>
/// <remarks>Category v290w53.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>One test per repaired fault.</summary>
  [TestFixture]
  [Category('v290w53')]
  TDLV290W53Test = class
  strict private
    FWork: string;
    procedure Put(const pName, pText: string);
    function Run(const pArguments: TArray<string>): TDLRunResult;
    function BundleOf(const pOutRoot, pTarget, pDb: string): string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A queue whose constructor raised before it had a thread is destroyed without a second fault.</summary>
    [Test] procedure WriteQueue_WithoutThreadIsDestroyed;
    /// <summary>A queue with a thread still ends it.</summary>
    [Test] procedure WriteQueue_WithThreadIsDestroyed;
    /// <summary>findings-map on a document with a long path draws its chart; two documents get two folders, one document one.</summary>
    [Test] procedure FindingsMap_LongTargetFits;
    /// <summary>A name the implementation section of a used unit declares is not ambiguous; two interface names still are.</summary>
    [Test] procedure Ambiguous_OnlyInterfaceNames;
    /// <summary>`sql` with a bare statement says that --query is missing.</summary>
    [Test] procedure Sql_BareStatementNamesTheFlag;
    /// <summary>A damaged archive is refused with the first exception as the inner one.</summary>
    [Test] procedure Zip_KeepsTheFirstException;
    /// <summary>LSP proxy: a new settings file waits while another thread tells the client about a document of the same server.</summary>
    [Test] procedure Proxy_SettingsFileWaitsForTheServer;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  System.Zip,
  Winapi.Windows,
  DRagLint.LSP.Server,
  DRagLint.FieldRepo.TextBackup,
  DRagLint.FieldRepo.ZipBackup,
  DragLint.Plugin.LspWriteQueue,
  DLT.Json,
  DLT.WorkDir;

// positive-control: ambiguous-unit-reference
const
  AREA = 'v290w53';
  RULE = 'ambiguous-unit-reference';
  LONGEST_PATH = 259;
  PROGRAM_TEXT = 'program P;~uses~  UShown in ''UShown.pas'',~  UHidden in ''UHidden.pas'',~  UBoth in ''UBoth.pas'',~  UUser in ''UUser.pas'';~begin~end.~';
  SHOWN_UNIT = 'unit UShown;~interface~function Hidden: Integer;~function Both: Integer;~implementation~' +
    'function Hidden: Integer;~begin~  Result := 1;~end;~function Both: Integer;~begin~  Result := 1;~end;~end.~';
  HIDDEN_UNIT = 'unit UHidden;~interface~procedure Go;~implementation~function Hidden: Integer;~begin~  Result := 2;~end;~' +
    'procedure Go;~begin~  Writeln(Hidden);~end;~end.~';
  BOTH_UNIT = 'unit UBoth;~interface~function Both: Integer;~implementation~function Both: Integer;~begin~  Result := 2;~end;~end.~';
  USER_UNIT = 'unit UUser;~interface~uses UShown, UHidden, UBoth;~procedure Show;~implementation~procedure Show;~begin~' +
    '  Go;~  Writeln(Hidden);~  Writeln(Both);~end;~end.~';
  LINE_OF_BOTH = '10';

procedure TDLV290W53Test.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLV290W53Test.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV290W53Test.Put(const pName, pText: string);
begin
  TFile.WriteAllText(TPath.Combine(FWork, pName), pText.Replace('~', #13#10), TEncoding.ASCII);
end;

function TDLV290W53Test.Run(const pArguments: TArray<string>): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArguments, FWork);
end;

procedure TDLV290W53Test.WriteQueue_WithoutThreadIsDestroyed;
begin
  { an object without its constructor is what the destructor gets when the constructor raises at its first line }
  var Queue: TDLLspWriteQueue:= TDLLspWriteQueue(TDLLspWriteQueue.NewInstance);
  Queue.Free;
  Assert.Pass;
end;

procedure TDLV290W53Test.WriteQueue_WithThreadIsDestroyed;
begin
  var Started: UInt64:= GetTickCount64;
  var Queue: TDLLspWriteQueue:= TDLLspWriteQueue.Create(INVALID_HANDLE_VALUE, 1, nil);
  Queue.Free;
  Assert.IsTrue(GetTickCount64 - Started < 1500, 'the writer ended at once, not after the limit of the join');
end;

{ The bundle folder of one findings-map run. }
function TDLV290W53Test.BundleOf(const pOutRoot, pTarget, pDb: string): string;
begin
  var Answer: TDLRunResult:= Run(['ask', 'findings-map', '--target', pTarget, '--db', pDb, '--plain', '--out-root', pOutRoot]);
  Assert.AreEqual(0, Integer(Answer.ExitCode), Answer.StdOut + Answer.StdErr);
  Result:= '';
  for var Name: string in TDirectory.GetFiles(pOutRoot, 'graph.svg', TSearchOption.soAllDirectories) do
    Result:= Result + TPath.GetDirectoryName(Name) + '|';
end;

procedure TDLV290W53Test.FindingsMap_LongTargetFits;
begin
  Put('UShown.pas', SHOWN_UNIT);
  var Db: string:= TPath.Combine(FWork, 'P.sqlite');
  Assert.AreEqual(0, Integer(Run(['index', TPath.Combine(FWork, 'UShown.pas'), '--db', Db]).ExitCode));
  var Stem: string:= StringOfChar('d', LONGEST_PATH - Length(FWork) - Length('\_1.json') - 4);
  Put(Stem + '_1.json', '[]');
  Put(Stem + '_2.json', '[]');
  var OutRoot: string:= TPath.Combine(FWork, 'out');
  var First: string:= BundleOf(OutRoot, TPath.Combine(FWork, Stem + '_1.json'), Db);
  Assert.AreEqual(First, BundleOf(OutRoot, TPath.Combine(FWork, Stem + '_1.json'), Db), 'a refresh goes to the same folder');
  Assert.AreEqual<NativeInt>(2, Length(BundleOf(OutRoot, TPath.Combine(FWork, Stem + '_2.json'), Db).Split(['|'], TStringSplitOptions.ExcludeEmpty)),
    'another document, another folder');
end;

procedure TDLV290W53Test.Ambiguous_OnlyInterfaceNames;
begin
  Put('UShown.pas', SHOWN_UNIT);
  Put('UHidden.pas', HIDDEN_UNIT);
  Put('UBoth.pas', BOTH_UNIT);
  Put('UUser.pas', USER_UNIT);
  Put('P.dpr', PROGRAM_TEXT);
  Put('lint.json', '{}');
  var Db: string:= TPath.Combine(FWork, 'P.sqlite');
  Assert.AreEqual(0, Integer(Run(['index', '--project', TPath.Combine(FWork, 'P.dpr'), '--db', Db]).ExitCode));
  var Found: TDLFindings:= TDLJson.Findings(Run(['lint-all', '--db', Db, '--rule', RULE, '--json', '--config',
    TPath.Combine(FWork, 'lint.json')]).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  var Lines: string:= '';
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = RULE then Lines:= Trim(Lines + ' ' + Item.StartLine.ToString);
  Assert.AreEqual(LINE_OF_BOTH, Lines);
end;

procedure TDLV290W53Test.Sql_BareStatementNamesTheFlag;
begin
  Put('UShown.pas', SHOWN_UNIT);
  var Db: string:= TPath.Combine(FWork, 'P.sqlite');
  Assert.AreEqual(0, Integer(Run(['index', TPath.Combine(FWork, 'UShown.pas'), '--db', Db]).ExitCode));
  var Answer: TDLRunResult:= Run(['sql', 'SELECT 1', '--db', Db]);
  Assert.AreEqual(2, Integer(Answer.ExitCode));
  Assert.Contains(Answer.StdErr, '--query is missing before the statement');
  Assert.DoesNotContain(Run(['sql', '--db', Db]).StdErr, 'is missing before', 'nothing typed: the usage text only');
end;

procedure TDLV290W53Test.Zip_KeepsTheFirstException;
begin
  { an archive without the mark of a backup: the first exception is the one of the archive reader }
  var Zip: TZipFile:= TZipFile.Create;
  try
    Zip.Open(TPath.Combine(FWork, 'bad.zip'), zmWrite);
    Zip.Add(TEncoding.ASCII.GetBytes('x'), 'other.txt');
    Zip.Close;
  finally
    Zip.Free;
  end;
  try
    RestoreRepositoryZip(TPath.Combine(FWork, 'bad.zip'), TPath.Combine(FWork, 'repo.sqlite'), False);
  except
    on E: ERepoBackupFormatError do
    begin
      Assert.IsNotNull(E.InnerException, 'the first exception is lost');
      Exit;
    end;
  end;
  Assert.Fail('a damaged archive was accepted');
end;

procedure TDLV290W53Test.Proxy_SettingsFileWaitsForTheServer;
const
  STILL_WAITING_MS = 700;
  END_MS = 20000;
begin
  Put('UShown.pas', SHOWN_UNIT);
  Put('App.dpr', 'program App;~begin~end.~');
  var Db: string:= TPath.Combine(FWork, 'P.sqlite');
  Assert.AreEqual(0, Integer(Run(['index', TPath.Combine(FWork, 'UShown.pas'), '--db', Db]).ExitCode));
  var UnitPath: string:= TPath.Combine(FWork, 'UShown.pas');
  var SettingsFile: string:= TPath.Combine(FWork, 'App.delphilsp.json');
  var Inside: TEvent:= TEvent.Create(nil, True, False, '');
  var GoOn: TEvent:= TEvent.Create(nil, True, False, '');
  var Server: TLSPServer:= TLSPServer.Create(TArray<string>.Create(Db));
  var Teller: TThread:= nil;
  var Changer: TThread:= nil;
  try
    { the client writer stands still while the server tells it about the open document }
    Server.EnableProxyNotices(
      procedure(pJson: string)
      begin
        Inside.SetEvent;
        GoOn.WaitFor(END_MS);
      end);
    Teller:= TThread.CreateAnonymousThread(
      procedure
      begin
        Server.AnnounceProxyOpen(UnitPath);
      end);
    Teller.FreeOnTerminate:= False;
    Teller.Start;
    Assert.IsTrue(Inside.WaitFor(END_MS) = wrSignaled, 'the document was announced');
    Changer:= TThread.CreateAnonymousThread(
      procedure
      begin
        Server.ApplyClientSettingsFile(SettingsFile);
      end);
    Changer.FreeOnTerminate:= False;
    Changer.Start;
    Assert.AreEqual<Cardinal>(WAIT_TIMEOUT, WaitForSingleObject(Changer.Handle, STILL_WAITING_MS), 'the caches were cleared under the other thread');
    GoOn.SetEvent;
    Assert.AreEqual<Cardinal>(WAIT_OBJECT_0, WaitForSingleObject(Changer.Handle, END_MS), 'the settings file was applied');
  finally
    GoOn.SetEvent;
    for var Item: TThread in TArray<TThread>.Create(Changer, Teller) do
      if Item <> nil then
      begin
        Item.WaitFor;
        Item.Free;
      end;
    Server.Free;
    GoOn.Free;
    Inside.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290W53Test);

end.