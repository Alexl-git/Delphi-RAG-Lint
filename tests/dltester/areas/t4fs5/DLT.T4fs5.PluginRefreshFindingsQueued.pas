unit DLT.T4fs5.PluginRefreshFindingsQueued;

/// <summary>Twin of run_plugin_refresh_findings_queued.ps1 (session 74): the IDE plugin's refresh-findings path must build a coalescing JOB (JobQueue.Enqueue, CoalesceKey 'refresh-findings:' + LowerCase(ADb)) instead of a detached CreateProcessW spawn, and both call sites must go through EnqueueRefreshFindings.</summary>
/// <remarks>Same 9 checks as the runner (1:1). A source guard over src\delphi-plugin\DragLint.Plugin.Editor.pas (read-only repo file; no engine, no DB). The runner was listed lsp/serve-blocked by a keyword match only. The two POSITIVE CONTROLs re-run the body extraction over a deliberately broken copy of the text. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_plugin_refresh_findings_queued.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5PluginRefreshFindingsQueuedTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Reads the plugin source once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RefreshFindingsQueuedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

/// <summary>The body of `procedure EnqueueRefreshFindings ... end; // procedure`; '' when absent (so body checks fail loudly, never vacuously).</summary>
function RefreshBody(const pSrc: string): string;
begin
  Result:= '';
  var S: Integer:= pSrc.IndexOf('procedure EnqueueRefreshFindings(');
  if S < 0 then
    Exit;
  var E: Integer:= pSrc.IndexOf('end; // procedure', S);
  if E >= 0 then
    Result:= pSrc.Substring(S, E - S);
end;

procedure TDLT4fs5PluginRefreshFindingsQueuedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  var Body: string:= RefreshBody(Text);
  FRec.Add('the procedure exists (guard is anchored to something real)', Body <> '');
  FRec.Add('the old bypassing name SpawnRefreshFindings is gone from the plugin source', not Text.Contains('SpawnRefreshFindings'));
  FRec.Add('the refresh path does NOT call CreateProcessW (that WAS the bypass)', (Body <> '') and not Body.Contains('CreateProcessW'));
  FRec.Add('the refresh path enqueues onto the job queue', (Body <> '') and Body.Contains('JobQueue.Enqueue'));
  FRec.Add('it sets a CoalesceKey, so a burst of saves collapses to one pending sweep', (Body <> '') and TRegEx.IsMatch(Body, 'CoalesceKey\s*:=\s*''refresh-findings:''', [roIgnoreCase]));
  FRec.Add('the CoalesceKey is keyed on the DATABASE, not the project or the file',
    (Body <> '') and TRegEx.IsMatch(Body, 'CoalesceKey\s*:=\s*''refresh-findings:''\s*\+\s*LowerCase\(ADb\)', [roIgnoreCase]));
  var Sites: Integer:= TRegEx.Matches(Text, 'EnqueueRefreshFindings\(GetActiveProjectFile').Count;
  FRec.Add('both known call sites (save hook + idle tick) go through the enqueue path', Sites = 2, 'found ' + IntToStr(Sites));
  var BrokenBody: string:= RefreshBody(Text.Replace('JobQueue.Enqueue(Job);', 'CreateProcessW(nil, @CmdLineW[0], nil, nil, False, 0, nil, nil, SI, PI);'));
  FRec.Add('POSITIVE CONTROL: a planted CreateProcessW in that body FAILS the bypass check', (BrokenBody <> '') and BrokenBody.Contains('CreateProcessW'));
  FRec.Add('POSITIVE CONTROL: removing the enqueue FAILS the queue check', (BrokenBody <> '') and not BrokenBody.Contains('JobQueue.Enqueue'));
end;

procedure TDLT4fs5PluginRefreshFindingsQueuedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5PluginRefreshFindingsQueuedTest.T1RefreshFindingsQueuedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RefreshFindingsQueuedCheck', ['the procedure exists (guard is anchored to something real)', 'the old bypassing name SpawnRefreshFindings is gone from the plugin source',
    'the refresh path does NOT call CreateProcessW (that WAS the bypass)', 'the refresh path enqueues onto the job queue', 'it sets a CoalesceKey, so a burst of saves collapses to one pending sweep',
    'the CoalesceKey is keyed on the DATABASE, not the project or the file', 'both known call sites (save hook + idle tick) go through the enqueue path',
    'POSITIVE CONTROL: a planted CreateProcessW in that body FAILS the bypass check', 'POSITIVE CONTROL: removing the enqueue FAILS the queue check']);
  TDUnitX.RegisterTestFixture(TDLT4fs5PluginRefreshFindingsQueuedTest);

end.
