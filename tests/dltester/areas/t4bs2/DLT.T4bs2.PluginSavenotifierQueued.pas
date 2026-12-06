unit DLT.T4bs2.PluginSavenotifierQueued;

/// <summary>Twin of run_plugin_savenotifier_queued.ps1 (DTEST4B slice 2, 1.68): source guard (deep review F6): the SaveNotifier per-file fallback goes through the job queue (QueueFileReindexJob, BuildFileIndexJob, JobQueue.Enqueue, exit code read in OnDone) and no detached spawn, StrPCopy or fixed WideChar buffer is left; six planted-source positive controls.</summary>
/// <remarks>No engine call: the twin reads src\delphi-plugin\DragLint.Plugin.SaveNotifier.pas of this tree. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_plugin_savenotifier_queued.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2PluginSavenotifierQueuedTest = class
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
    procedure T1PluginSavenotifierQueuedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions,
  DLT.T4bs2.Common;

const
  CheckNames: array[0..10] of string = (
    'AfterSave exists (guard anchored to something real)', 'QueueFileReindexJob exists', 'no CreateProcessW anywhere in the unit',
    'no DETACHED_PROCESS anywhere in the unit', 'no StrPCopy anywhere in the unit', 'no fixed WideChar command buffer',
    'the old name SpawnIndexerFile is gone', 'the AfterSave fallback calls QueueFileReindexJob', 'the fallback builds the shared file job',
    'the fallback enqueues onto the job queue', 'the fallback reads the exit code in OnDone');

function GetBody(const pSrc, pHeader, pTag: string): string;
begin
  Result:= '';
  var S: Integer:= pSrc.IndexOf(pHeader);
  if S < 0 then
    Exit;
  var E: Integer:= pSrc.IndexOf('end; // ' + pTag, S);
  if E < 0 then
    Exit;
  Result:= pSrc.Substring(S, E - S);
end;

function TestSource(const pText: string): TArray<Boolean>;
begin
  var After: string:= GetBody(pText, 'procedure TDragLintSaveNotifier.AfterSave;', 'procedure');
  var Queue: string:= GetBody(pText, 'procedure QueueFileReindexJob(', 'procedure');
  SetLength(Result, Length(CheckNames));
  Result[0]:= After <> '';
  Result[1]:= Queue <> '';
  Result[2]:= not pText.Contains('CreateProcessW');
  Result[3]:= not pText.Contains('DETACHED_PROCESS');
  Result[4]:= not pText.Contains('StrPCopy');
  Result[5]:= not TRegEx.IsMatch(pText, 'array\s*\[\s*0\s*\.\.\s*\d+\s*\]\s+of\s+WideChar', [roIgnoreCase]);
  Result[6]:= not pText.Contains('SpawnIndexerFile');
  Result[7]:= (After <> '') and After.Contains('QueueFileReindexJob(');
  Result[8]:= (Queue <> '') and Queue.Contains('BuildFileIndexJob(');
  Result[9]:= (Queue <> '') and Queue.Contains('JobQueue.Enqueue(');
  Result[10]:= (Queue <> '') and TRegEx.IsMatch(Queue, 'OnDone\s*:=', [roIgnoreCase]) and Queue.Contains('AExit');
end;

procedure TDLT4bs2PluginSavenotifierQueuedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.SaveNotifier.pas'), TEncoding.ASCII);
  var R: TArray<Boolean>:= TestSource(Text);
  for var I: Integer:= 0 to High(R) do
    FRec.Add(CheckNames[I], R[I]);
  var Planted: string:= StringReplace(Text, 'JobQueue.Enqueue(Job);',
    'StrPCopy(CmdLineBuf, CmdLine); CreateProcessW(nil, CmdLineBuf, nil, nil, False, CREATE_NO_WINDOW or DETACHED_PROCESS, nil, nil, SI, PI);', [rfReplaceAll]);
  Planted:= StringReplace(Planted, 'QueueFileReindexJob(ExePath', 'SpawnIndexerFile(ExePath', [rfReplaceAll]);
  var P: TArray<Boolean>:= TestSource(Planted);
  FRec.Add('POSITIVE CONTROL: the plant actually changed the copy', Planted <> Text);
  FRec.Add('POSITIVE CONTROL: a planted CreateProcessW fails its check', not P[2]);
  FRec.Add('POSITIVE CONTROL: a planted StrPCopy fails its check', not P[4]);
  FRec.Add('POSITIVE CONTROL: a planted SpawnIndexerFile call fails its check', not P[6]);
  FRec.Add('POSITIVE CONTROL: removing the enqueue fails the queue check', not P[9]);
  var Buf: TArray<Boolean>:= TestSource(Text + #13#10'var X: array[0..1023] of WideChar;');
  FRec.Add('POSITIVE CONTROL: a planted fixed WideChar buffer fails its check', not Buf[5]);
end;

procedure TDLT4bs2PluginSavenotifierQueuedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2PluginSavenotifierQueuedTest.T1PluginSavenotifierQueuedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1PluginSavenotifierQueuedCheck', [
    'AfterSave exists (guard anchored to something real)', 'QueueFileReindexJob exists', 'no CreateProcessW anywhere in the unit',
    'no DETACHED_PROCESS anywhere in the unit', 'no StrPCopy anywhere in the unit', 'no fixed WideChar command buffer', 'the old name SpawnIndexerFile is gone',
    'the AfterSave fallback calls QueueFileReindexJob', 'the fallback builds the shared file job', 'the fallback enqueues onto the job queue',
    'the fallback reads the exit code in OnDone', 'POSITIVE CONTROL: the plant actually changed the copy', 'POSITIVE CONTROL: a planted CreateProcessW fails its check',
    'POSITIVE CONTROL: a planted StrPCopy fails its check', 'POSITIVE CONTROL: a planted SpawnIndexerFile call fails its check',
    'POSITIVE CONTROL: removing the enqueue fails the queue check', 'POSITIVE CONTROL: a planted fixed WideChar buffer fails its check']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2PluginSavenotifierQueuedTest);

end.
