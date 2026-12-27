unit DLT.V290w57.Savers;

/// <summary>2.9 W5-7: programs that change different values of one settings file at the same moment keep each other's values.</summary>
/// <remarks>Category v290w57. The *Processes* tests start the engine itself, several at once; the others race threads, each with
/// a store of its own, over the routines the plugin and the console use.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Read-change-write of every settings / JSON file under several savers.</summary>
  [TestFixture]
  [Category('v290w57')]
  TDLV290w57SaversTest = class
  private
    FFx: TC4Fx;
    procedure Engine(const pArgs: TArray<string>);
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>`settings set` of five keys in five processes at once, 60 rounds: after each round all five values are the new ones,
    /// and a comment written by hand is still there.</summary>
    [Test] procedure SettingsProcesses_KeepEachKey;
    /// <summary>`workspace add` in five processes at once: every project is in the file.</summary>
    [Test] procedure WorkspaceProcesses_KeepEachProject;
    /// <summary>`register-project --apply` in five processes at once: every section is in the manifest.</summary>
    [Test] procedure RegisterProcesses_KeepEachSection;
    /// <summary>Five stores, each opened before the others wrote, 60 rounds.</summary>
    [Test] procedure SettingsStores_KeepEachKey;
    /// <summary>A store opened before another one wrote changes only its own key, by set and by unset.</summary>
    [Test] procedure StaleStore_ChangesOnlyItsKey;
    /// <summary>Two platforms are written into the context defaults at once, 60 rounds.</summary>
    [Test] procedure ContextDefaults_KeepBothPlatforms;
    /// <summary>Five lint profiles are saved into one config at once, 60 rounds.</summary>
    [Test] procedure LintProfiles_KeepEachProfile;
    /// <summary>Two editors loaded one manifest; each adds a section; both sections are in the file.</summary>
    [Test] procedure ManifestEdits_OfTwoEditors_AreBothKept;
    /// <summary>A section that another editor deleted meanwhile does not come back with the next save.</summary>
    [Test] procedure ManifestEdits_DeletedSection_StaysDeleted;
    /// <summary>A settings file that is away for a moment is read when it is back, not taken for "no settings".</summary>
    [Test] procedure FileAwayForAMoment_IsNotEmpty;
    /// <summary>A file that a saver at work has taken away is waited for, also by a process that never saw it.</summary>
    [Test] procedure FileBeingReplaced_IsThere;
    /// <summary>A lock that is not given back ends the wait with a message that names the file; nothing is written.</summary>
    [Test] procedure HeldLock_EndsWithAMessage;
    /// <summary>The lock of a saver that died is free.</summary>
    [Test] procedure DeadHolder_DoesNotBlock;
    /// <summary>A file that holds no JSON object is never written over: the save raises and every byte stays.</summary>
    /// <param name="pSaver">Which saver: store, lint, profile, revert or ai.</param>
    [Test]
    [TestCase('settings store', 'store')]
    [TestCase('lint config', 'lint')]
    [TestCase('lint profile', 'profile')]
    [TestCase('AI page', 'ai')]
    procedure Unparsable_IsNeverWrittenOver(const pSaver: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.SyncObjs,
  DLT.Process,
  DLT.T3s1.Common,
  DRagLint.Core.ContextDefaults,
  DRagLint.Core.JsonFile,
  DRagLint.Index.Manifest,
  DRagLint.Lint.Config,
  DRagLint.Lint.ConfigWriter,
  DRagLint.Project.Settings,
  DragLint.Plugin.AiDescribeModel;

const
  ROUNDS       = 60;
  SAVERS       = 5;
  RUN_MS       = 300000;
  AWAY_MS      = 120;
  KEYS: array[0..SAVERS - 1] of string = ('reportsDir', 'fieldRepository', 'backupDir', 'lint.config', 'lint.profile');
  STORE_FILE   = '_D-RAG\drag-lint-project.json';
  BROKEN_TEXT  = '{ "mine": "a comma is missing" "other": 1 }';

type
  /// <summary>One saver of a race: its number, 0 based.</summary>
  TSaver = reference to procedure(pIndex: Integer);

/// <summary>Runs pSaver once in each of pCount threads that start together; an exception of any of them fails the test.</summary>
procedure Race(pCount: Integer; const pSaver: TSaver);
begin
  var Threads: TArray<TThread>:= nil;
  var Errors: TArray<string>;
  SetLength(Errors, pCount);
  var Go: TEvent:= TEvent.Create(nil, True, False, '');
  try
    var MakeSaver: TFunc<Integer, TThread>:= function(pIndex: Integer): TThread
      begin
        Result:= TThread.CreateAnonymousThread(procedure
          begin
            try
              Go.WaitFor(INFINITE);
              pSaver(pIndex);
            except  // dl:ok try-except-swallowed@b641 -- REVIEWED 2026-12-26 W5-7: the text is recorded and asserted empty after the race
              on E: Exception do Errors[pIndex]:= E.ClassName + ': ' + E.Message; { asserted empty below }
            end;
          end);
        Result.FreeOnTerminate:= False;
      end;
    for var I: Integer:= 0 to pCount - 1 do Threads:= Threads + [MakeSaver(I)];
    for var T: TThread in Threads do T.Start;
    Go.SetEvent;
    for var T: TThread in Threads do T.WaitFor;
  finally
    for var T: TThread in Threads do T.Free;
    Go.Free;
  end;
  Assert.AreEqual('', string.Join('', Errors), 'a saver raised');
end;

/// <summary>The text value at a dotted path of a JSON file; '' when it is not there.</summary>
function ValueIn(const pFile, pPath: string): string;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pFile, TEncoding.UTF8));
  try
    Assert.IsTrue(Root is TJSONObject, pFile + ' is a JSON object');
    var Found: TJSONValue:= Root.FindValue(pPath);
    Result:= if Found = nil then '' else Found.Value;
  finally
    Root.Free;
  end;
end;

procedure TDLV290w57SaversTest.Setup;
begin
  FFx:= TC4Fx.Create('v290w57');
end;

procedure TDLV290w57SaversTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290w57SaversTest.Engine(const pArgs: TArray<string>);
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, pArgs, FFx.Work, RUN_MS);
  if Ran.ExitCode <> 0 then raise EInvalidOpException.CreateFmt('exit %d of %s: %s', [Ran.ExitCode, string.Join(' ', pArgs), Ran.Both]);
end;

procedure TDLV290w57SaversTest.SettingsProcesses_KeepEachKey;
begin
  var Target: string:= FFx.P(STORE_FILE);
  TDirectory.CreateDirectory(ExtractFileDir(Target));
  TFile.WriteAllText(Target, '{ "_comment": "by hand" }', TEncoding.ASCII);
  var Lost: TArray<string>:= nil;
  for var Round: Integer:= 1 to ROUNDS do
  begin
    var Want: string:= 'r' + IntToStr(Round);
    Race(SAVERS, procedure(pIndex: Integer)
      begin
        Engine(['settings', 'set', KEYS[pIndex], Want, '--project', FFx.Work]);
      end);
    for var Key: string in KEYS do
      if ValueIn(Target, Key) <> Want then Lost:= Lost + [Want + ':' + Key];
    if ValueIn(Target, '_comment') <> 'by hand' then Lost:= Lost + [Want + ':_comment'];
  end;
  Assert.AreEqual('', string.Join(' ', Lost), Format('%d values lost in %d rounds', [Length(Lost), ROUNDS]));
end;

procedure TDLV290w57SaversTest.WorkspaceProcesses_KeepEachProject;
const
  TURNS = 6;
begin
  var Config: string:= FFx.P('.drag-lint-workspace.json');
  TFile.WriteAllText(Config, '{ "name": "w57", "projects": [] }', TEncoding.ASCII);
  for var Turn: Integer:= 1 to TURNS do
    Race(SAVERS, procedure(pIndex: Integer)
      begin
        Engine(['workspace', 'add', Format('p%d_%d.dproj', [Turn, pIndex]), '--config', Config]);
      end);
  var Text: string:= TFile.ReadAllText(Config);
  for var Turn: Integer:= 1 to TURNS do
    for var I: Integer:= 0 to SAVERS - 1 do Assert.Contains(Text, Format('"p%d_%d.dproj"', [Turn, I]));
end;

procedure TDLV290w57SaversTest.RegisterProcesses_KeepEachSection;
const
  TURNS = 6;
begin
  var Manifest: string:= FFx.P('m.json');
  TFile.WriteAllText(Manifest, '{ "settings": {}, "indexes": { "sections": [] } }', TEncoding.ASCII);
  for var Turn: Integer:= 1 to TURNS do
    Race(SAVERS, procedure(pIndex: Integer)
      begin
        var Name: string:= Format('P%d_%d', [Turn, pIndex]);
        FFx.Put(Name + '\' + Name + '.dproj', '<Project></Project>');
        Engine(['register-project', FFx.P(Name + '\' + Name + '.dproj'), '--apply', '--manifest', Manifest]);
      end);
  var Text: string:= TFile.ReadAllText(Manifest);
  for var Turn: Integer:= 1 to TURNS do
    for var I: Integer:= 0 to SAVERS - 1 do Assert.Contains(Text, Format('"name": "P%d_%d"', [Turn, I]));
end;

procedure TDLV290w57SaversTest.SettingsStores_KeepEachKey;
begin
  var Stores: TArray<TProjectSettings>:= nil;
  try
    for var I: Integer:= 0 to SAVERS - 1 do Stores:= Stores + [TProjectSettings.Create(FFx.Work)];
    Race(SAVERS, procedure(pIndex: Integer)
      begin
        for var Round: Integer:= 1 to ROUNDS do Stores[pIndex].SetValue(KEYS[pIndex], 'r' + IntToStr(Round), False);
      end);
    for var Key: string in KEYS do Assert.AreEqual('r' + IntToStr(ROUNDS), ValueIn(FFx.P(STORE_FILE), Key), Key);
  finally
    for var S: TProjectSettings in Stores do S.Free;
  end;
end;

procedure TDLV290w57SaversTest.StaleStore_ChangesOnlyItsKey;
begin
  var Early: TProjectSettings:= nil;
  var Late: TProjectSettings:= TProjectSettings.Create(FFx.Work);
  try
    Late.SetValue('backupDir', 'old', False);
    Early:= TProjectSettings.Create(FFx.Work);
    Late.SetValue('reportsDir', 'late', False);
    Early.SetValue('fieldRepository', 'early', False);
    Assert.AreEqual('late', ValueIn(FFx.P(STORE_FILE), 'reportsDir'), 'after a set of the older store');
    Assert.AreEqual('"late"', Early.Get('reportsDir').ValueJson, 'the older store knows the value too');
    Late.SetValue('reportsDir', 'later', False);
    Assert.IsTrue(Early.Unset('backupDir', False));
    Assert.AreEqual('later', ValueIn(FFx.P(STORE_FILE), 'reportsDir'), 'after an unset of the older store');
    Assert.AreEqual('', ValueIn(FFx.P(STORE_FILE), 'backupDir'));
    Assert.AreEqual('early', ValueIn(FFx.P(STORE_FILE), 'fieldRepository'));
  finally
    Late.Free;
    Early.Free;
  end;
end;

procedure TDLV290w57SaversTest.ContextDefaults_KeepBothPlatforms;
const
  PLATFORMS: array[0..1] of string = ('Win32', 'Win64');
begin
  var Target: string:= FFx.P('context-defaults.json');
  for var Round: Integer:= 1 to ROUNDS do
  begin
    var Want: string:= 'r' + IntToStr(Round);
    Race(Length(PLATFORMS), procedure(pIndex: Integer)
      begin
        MergeLibraryDefault(Target, PLATFORMS[pIndex], Want);
      end);
    for var P: string in PLATFORMS do Assert.AreEqual(Want, ValueIn(Target, 'libraries.' + P + '.libraryDb'), P);
  end;
end;

procedure TDLV290w57SaversTest.LintProfiles_KeepEachProfile;
begin
  var Target: string:= FFx.P('drag-lint-lint.json');
  TFile.WriteAllText(Target, '{ "exclude_paths": ["x"] }', TEncoding.ASCII);
  Race(SAVERS, procedure(pIndex: Integer)
    begin
      for var Round: Integer:= 1 to ROUNDS do
      begin
        var Config: TLintConfig:= TLintConfigWriter.LoadOrDefault('');
        TLintConfigWriter.SetSeverity(Config, 'empty-except', 'r' + IntToStr(Round));
        TLintConfigWriter.SaveToProfile(Target, 'P' + IntToStr(pIndex), Config);
      end;
    end);
  for var I: Integer:= 0 to SAVERS - 1 do
    Assert.AreEqual('r' + IntToStr(ROUNDS), ValueIn(Target, Format('profiles.P%d.severity["empty-except"]', [I])), 'profile ' + IntToStr(I));
  Assert.AreEqual('x', ValueIn(Target, 'exclude_paths[0]'));
end;

/// <summary>A section with one include folder.</summary>
function Section(const pName: string): TIndexSection;
begin
  Result:= Default(TIndexSection);
  Result.Name:= pName;
  Result.Include:= ['C:\none\' + pName];
end;

procedure TDLV290w57SaversTest.ManifestEdits_OfTwoEditors_AreBothKept;
begin
  var Target: string:= FFx.P('m.json');
  TFile.WriteAllText(Target, '{ "note": "by hand", "indexes": { "sections": [ { "name": "Old", "include": ["C:\\none"] } ] } }', TEncoding.ASCII);
  var Text: string:= TFile.ReadAllText(Target);
  var One: TIndexManifest:= TManifestIO.ParseText(Text, FFx.Work);
  var Two: TIndexManifest:= TManifestIO.ParseText(Text, FFx.Work);
  One.Sections:= One.Sections + [Section('One')];
  Two.Sections:= Two.Sections + [Section('Two')];
  TManifestIO.SaveEdits(Text, One, Target);
  TManifestIO.SaveEdits(Text, Two, Target);
  Text:= TFile.ReadAllText(Target);
  for var Name: string in ['Old', 'One', 'Two'] do Assert.Contains(Text, Format('"name": "%s"', [Name]));
  Assert.AreEqual('by hand', ValueIn(Target, 'note'));
end;

procedure TDLV290w57SaversTest.ManifestEdits_DeletedSection_StaysDeleted;
begin
  var Target: string:= FFx.P('m.json');
  TFile.WriteAllText(Target, '{ "indexes": { "sections": [ { "name": "Old", "include": ["C:\\none"] }, { "name": "Gone", "include": ["C:\\gone"] } ] } }',
    TEncoding.ASCII);
  var Text: string:= TFile.ReadAllText(Target);
  var One: TIndexManifest:= TManifestIO.ParseText(Text, FFx.Work);
  var Two: TIndexManifest:= TManifestIO.ParseText(Text, FFx.Work);
  SetLength(One.Sections, 1);
  Two.Sections:= Two.Sections + [Section('Two')];
  TManifestIO.SaveEdits(Text, One, Target);
  TManifestIO.SaveEdits(Text, Two, Target);
  Text:= TFile.ReadAllText(Target);
  Assert.Contains(Text, '"name": "Two"');
  Assert.DoesNotContain(Text, '"name": "Gone"');
end;

procedure TDLV290w57SaversTest.FileAwayForAMoment_IsNotEmpty;
begin
  var Target: string:= FFx.P(STORE_FILE);
  var Seen: TProjectSettings:= TProjectSettings.Create(FFx.Work);
  try
    Seen.SetValue('reportsDir', 'kept', False);
    TFile.Move(Target, Target + '.away');
    var Back: TThread:= TThread.CreateAnonymousThread(procedure  // dl:ok exception-escapes-thread@d9eb -- REVIEWED 2026-12-26 W5-7: TThread keeps it in FatalException and the assertions after the wait fail
      begin
        Sleep(AWAY_MS);
        TFile.Move(Target + '.away', Target);
      end);
    Back.FreeOnTerminate:= False;
    try
      Back.Start;
      Seen.SetValue('backupDir', 'new', False);
      Back.WaitFor;
      Assert.IsTrue(Back.FatalException = nil, 'the file could be moved back: nobody wrote a new one meanwhile');
    finally
      Back.Free;
    end;
    Assert.AreEqual('kept', ValueIn(Target, 'reportsDir'));
    Assert.AreEqual('new', ValueIn(Target, 'backupDir'));
  finally
    Seen.Free;
  end;
end;

/// <summary>A thread that holds the lock of pPath until pGo is set, then does pLast, still under the lock.</summary>
/// <remarks>Returns when the lock is held. The caller frees the thread.</remarks>
function Holder(const pPath: string; pGo: TEvent; const pLast: TProc): TThread;
begin
  var Taken: TEvent:= TEvent.Create(nil, True, False, '');
  try
    Result:= TThread.CreateAnonymousThread(procedure  // dl:ok exception-escapes-thread@1ced -- REVIEWED 2026-12-26 W5-7: TThread keeps it in FatalException and the assertions after the wait fail
      begin
        var Held: IInterface:= LockForUpdate(pPath);
        Taken.SetEvent;
        pGo.WaitFor(INFINITE);
        if Assigned(pLast) then pLast();
      end);
    Result.FreeOnTerminate:= False;
    Result.Start;
    Assert.IsTrue(Taken.WaitFor(RUN_MS) = wrSignaled, 'precondition: the other thread holds the lock');
  finally
    Taken.Free;
  end;
end;

procedure TDLV290w57SaversTest.FileBeingReplaced_IsThere;
begin
  var Target: string:= FFx.P('fresh.json');
  Assert.IsFalse(SettledFileExists(Target), 'control: no file and no saver');
  var Go: TEvent:= TEvent.Create(nil, True, False, '');
  var Saver: TThread:= Holder(Target, Go, procedure
    begin
      Sleep(AWAY_MS);
      TFile.WriteAllText(Target, '{}');
    end);
  try
    Go.SetEvent;
    Assert.IsTrue(SettledFileExists(Target), 'the saver was waited for');
  finally
    Saver.WaitFor;
    Saver.Free;
    Go.Free;
  end;
end;

procedure TDLV290w57SaversTest.HeldLock_EndsWithAMessage;
begin
  var Target: string:= FFx.P('held.json');
  TFile.WriteAllText(Target, '{}');
  var Go: TEvent:= TEvent.Create(nil, True, False, '');
  var Saver: TThread:= Holder(Target, Go, nil);
  try
    var Said: string:= '';
    try
      WriteFileAtomic(Target, TEncoding.ASCII.GetBytes('{ "new": 1 }'));
    except
      on E: EFileBusy do Said:= E.Message; { asserted below }
    end;
    Assert.Contains(Said, Target);
    Assert.Contains(Said, 'was not changed');
    Assert.AreEqual('{}', TFile.ReadAllText(Target));
  finally
    Go.SetEvent;
    Saver.WaitFor;
    Saver.Free;
    Go.Free;
  end;
  WriteFileAtomic(Target, TEncoding.ASCII.GetBytes('{ "new": 1 }'));
  Assert.AreEqual('1', ValueIn(Target, 'new'), 'control: free again');
end;

procedure TDLV290w57SaversTest.DeadHolder_DoesNotBlock;
begin
  var Target: string:= FFx.P('dead.json');
  var Left: IInterface:= nil;
  var Dead: TThread:= TThread.CreateAnonymousThread(procedure begin Left:= LockForUpdate(Target); end); { ends without giving it back }  // dl:ok exception-escapes-thread@fed2 -- REVIEWED 2026-12-26 W5-7: TThread keeps it in FatalException and the assertions after the wait fail
  Dead.FreeOnTerminate:= False;
  try
    Dead.Start;
    Dead.WaitFor;
    Assert.IsTrue(Left <> nil, 'precondition: the lock was taken');
    WriteFileAtomic(Target, TEncoding.ASCII.GetBytes('{ "new": 1 }'));
    Assert.AreEqual('1', ValueIn(Target, 'new'));
  finally
    Dead.Free;
  end;
end;

procedure TDLV290w57SaversTest.Unparsable_IsNeverWrittenOver(const pSaver: string);
begin
  var Target: string:= FFx.P(if pSaver = 'store' then STORE_FILE else 'x.json');
  var Config: TLintConfig:= TLintConfigWriter.LoadOrDefault('');
  var Store: TProjectSettings:= TProjectSettings.Create(FFx.Work); { opened while there was no file }
  try
    TDirectory.CreateDirectory(ExtractFileDir(Target));
    TFile.WriteAllText(Target, BROKEN_TEXT, TEncoding.ASCII);
    var Said: string:= '';
    try
      if pSaver = 'store' then Store.SetValue('reportsDir', 'x', False)
      else if pSaver = 'lint' then TLintConfigWriter.SaveToFile(Target, Config)
      else if pSaver = 'profile' then TLintConfigWriter.SaveToProfile(Target, 'P', Config)
      else SaveAiPageSettings(Target, DefaultAiPageSettings);
    except
      on E: Exception do Said:= E.Message; { asserted below }
    end;
    Assert.AreEqual(BROKEN_TEXT, TFile.ReadAllText(Target), 'the file is as it was');
    Assert.Contains(Said, Target, 'the save says which file it did not write');
  finally
    Store.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290w57SaversTest);

end.
