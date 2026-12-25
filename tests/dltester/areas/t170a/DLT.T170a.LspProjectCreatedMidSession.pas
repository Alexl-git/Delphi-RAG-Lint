unit DLT.T170a.LspProjectCreatedMidSession;

/// <summary>Twin of run_lsp_project_created_mid_session_guard.ps1 (144 lspctx tail, 148 LS): a project file created while the language server runs is seen
/// without a restart. One LIVE `lsp` session (frames written over time on its stdin), explicit --db, no defaults file. OWN: a unit opened before its
/// .dproj exists has no project, then App.dproj is created, the file is closed and reopened and the project is App.dproj. SIB: only the sibling folder's
/// stamp changes (P.dproj lists ..\app2\uLoose2.pas). SAVE: the project appears while the file stays open and a didSave re-resolves it. KEEP: a file whose
/// project existed from the start keeps it on reopen.</summary>
/// <remarks>All 7 checks of the runner, one test case each. The session needs two 6 s settle pauses (the runner's own, so a loaded machine does not lose the
/// first opens). DRAGLINT_CONTEXT_DEFAULTS points at a missing file and DRAGLINT_LSP_REINDEX_EXE at the command interpreter for the whole session (both
/// restored at the end), so a pending fixture DB never starts a real run. The scratch folder is dropped when the fixture ends. Category t170a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lsp_project_created_mid_session_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170a')]
  TDLT170aLspProjectCreatedMidSessionTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole session once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MidSessionCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.Diagnostics,
  System.Generics.Collections,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T170a.Common;

const
  SettleMs = 6000;  // 3 s lost the first opens to the project files under a battery's load (the runner's own value)
  ContextLimitMs = 120000;  { no wait for a notice lasts longer; a missing one then fails its check }
  FIRST_OPENS = 4;
  PROJECTS_MADE = 3;
  ExitWaitMs = 60000;
  FrameWaitMs = 60000;
  DrainSliceMs = 200;

function PasText(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'procedure Do' + pName + ';'#13#10#13#10'implementation'#13#10#13#10'procedure Do' + pName +
    ';'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

function DprojText(const pInclude: string): string;
begin
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10'    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '  </PropertyGroup>'#13#10'  <ItemGroup>'#13#10'    <DCCReference Include="' + pInclude + '"/>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10;
end;

function UriOf(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/');
end;

procedure TDLT170aLspProjectCreatedMidSessionTest.SetupFixture;
var
  Pipe: TT4fPipe;
  Frames: TObjectList<TJSONObject>;

  /// the server writes diagnostics and notices while the client sleeps: read them as they come (the runner reads stdout on a task), or a full pipe stalls the server
  procedure Drain(pMs: Cardinal);
  begin
    var Sw: TStopwatch:= TStopwatch.StartNew;
    while Sw.ElapsedMilliseconds < pMs do
    begin
      var F: TJSONObject:= Pipe.ReadFrame(DrainSliceMs);
      if F <> nil then
        Frames.Add(F);
    end;
  end;

  /// SettleMs is too short on a busy machine: a project file made before the server resolved the first open answers that open. So wait for the notices.
  procedure DrainUntilContexts(pCount: Integer);
  begin
    var Sw: TStopwatch:= TStopwatch.StartNew;
    var Seen: Integer:= 0;
    repeat
      Drain(SettleMs);
      Seen:= 0;
      for var F: TJSONObject in Frames do
        if F.GetValue<string>('method', '') = 'draglint/context' then
          Inc(Seen);
    until (Seen >= pCount) or (Sw.ElapsedMilliseconds > ContextLimitMs);
  end;

  procedure Send(const pMethod, pParams: string);
  begin
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, pMethod, pParams)));
  end;

  procedure DocNote(const pMethod, pFile: string);
  begin
    Send(pMethod, '{"textDocument":{"uri":' + TT4fRpc.JStr(UriOf(pFile)) + '}}');
  end;

  procedure OpenDoc(const pFile: string);
  begin
    Send('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(UriOf(pFile)) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(TFile.ReadAllText(pFile)) + '}}');
  end;

begin
  FRec:= TS8Rec.Create('T1MidSessionCheck');
  Frames:= TObjectList<TJSONObject>.Create(True);
  var Work: string:= TDLWorkDir.New('lspmidproj');
  var SavedDef: string:= GetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS');
  var SavedRe: string:= GetEnvironmentVariable('DRAGLINT_LSP_REINDEX_EXE');
  Pipe:= nil;
  try
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(TPath.Combine(Work, 'no-defaults.json')));
    SetEnvironmentVariable('DRAGLINT_LSP_REINDEX_EXE', PChar(GetEnvironmentVariable('ComSpec')));
    var R: string:= TPath.Combine(Work, 'repo');
    for var D: string in ['.git', 'app', 'app2', 'app3', 'proj', 'proj3', 'kept'] do
      TDirectory.CreateDirectory(TPath.Combine(R, D));
    TDirectory.CreateDirectory(TPath.Combine(Work, 'lib'));
    var Own: string:= TPath.Combine(R, 'app\uLoose.pas');
    var Sib: string:= TPath.Combine(R, 'app2\uLoose2.pas');
    var Sav: string:= TPath.Combine(R, 'app3\uLoose3.pas');
    var Kept: string:= TPath.Combine(R, 'kept\uKept.pas');
    TL170.WriteAscii(Own, PasText('uLoose'));
    TL170.WriteAscii(Sib, PasText('uLoose2'));
    TL170.WriteAscii(Sav, PasText('uLoose3'));
    TL170.WriteAscii(Kept, PasText('uKept'));
    TL170.WriteAscii(TPath.Combine(R, 'kept\Kept.dproj'), DprojText('uKept.pas'));
    TL170.WriteAscii(TPath.Combine(Work, 'lib\uLib.pas'), PasText('uLib'));
    var Db: string:= TPath.Combine(Work, 'library-Win64.sqlite');
    TDLProcess.Run(TT3.Exe, ['index', TPath.Combine(Work, 'lib'), '--db', Db], Work, 600000);  // dl:ok large-magic-number@5886, magic-literal@5886 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it

    Pipe:= TT4fPipe.Create(TT3.Exe, ['lsp', '--db', Db], Work);
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')));
    Send('initialized', '{}');
    OpenDoc(Own);
    OpenDoc(Sib);
    OpenDoc(Kept);
    OpenDoc(Sav);
    DrainUntilContexts(FIRST_OPENS);  // the first opens are answered before the project files appear
    TL170.WriteAscii(TPath.Combine(R, 'app\App.dproj'), DprojText('uLoose.pas'));
    TL170.WriteAscii(TPath.Combine(R, 'proj\P.dproj'), DprojText('..\app2\uLoose2.pas'));
    TL170.WriteAscii(TPath.Combine(R, 'proj3\Q.dproj'), DprojText('..\app3\uLoose3.pas'));
    DocNote('textDocument/didClose', Own);
    DocNote('textDocument/didClose', Sib);
    DocNote('textDocument/didClose', Kept);
    OpenDoc(Own);
    OpenDoc(Sib);
    OpenDoc(Kept);
    DocNote('textDocument/didSave', Sav);  // still open: no didClose cleared its memo
    DrainUntilContexts(FIRST_OPENS + PROJECTS_MADE);  // let the save-triggered re-resolve answer before shutdown
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')));  // dl:ok large-magic-number@aac0 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
    Send('exit', '{}');
    Pipe.CloseStdIn;
    var Last: TJSONObject:= Pipe.ReadFrame(FrameWaitMs);
    while Last <> nil do
    begin
      Frames.Add(Last);
      Last:= Pipe.ReadFrame(FrameWaitMs);
    end;
    if not Pipe.WaitExit(ExitWaitMs) then
      Pipe.Kill;

    begin
      var Ctx: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
      try
        for var M: TJSONObject in Frames do
        begin
          if M.GetValue<string>('method', '') <> 'draglint/context' then
            Continue;
          var Prm: TJSONObject:= M.GetValue('params') as TJSONObject;
          var K: string:= Prm.GetValue<string>('uri');
          var Pr: string:= '';
          Prm.TryGetValue<string>('project', Pr);
          var L: TArray<string>:= nil;
          if not Ctx.TryGetValue(K, L) then
            L:= nil;
          Ctx.AddOrSetValue(K, L + [Pr]);
        end;
        // project of the I-th context notice of a file, '<no context>' when there is none
        var Proj: TFunc<string, Integer, string>:=
          function(pFile: string; pIdx: Integer): string
          begin
            var L: TArray<string>;
            Result:= if Ctx.TryGetValue(UriOf(pFile), L) and (Length(L) > pIdx) then L[pIdx] else '<no context>';
          end;
        FRec.Add('OWN control: first open -> a context notice, no project', (Proj(Own, 0) <> '<no context>') and (Proj(Own, 0) = ''), 'project=' + Proj(Own, 0));
        FRec.Add('OWN: reopened after App.dproj appeared -> project App.dproj', EndsText('\app\App.dproj', Proj(Own, 1)), 'project=' + Proj(Own, 1));
        FRec.Add('SIB control: first open -> no project', (Proj(Sib, 0) <> '<no context>') and (Proj(Sib, 0) = ''), 'project=' + Proj(Sib, 0));
        FRec.Add('SIB: reopened after proj\P.dproj appeared -> project P.dproj', EndsText('\proj\P.dproj', Proj(Sib, 1)), 'project=' + Proj(Sib, 1));
        FRec.Add('SAVE control: first open -> no project', (Proj(Sav, 0) <> '<no context>') and (Proj(Sav, 0) = ''), 'project=' + Proj(Sav, 0));
        FRec.Add('SAVE: saved (never closed) after proj3\Q.dproj appeared -> project Q.dproj', EndsText('\proj3\Q.dproj', Proj(Sav, 1)), 'project=' + Proj(Sav, 1));
        FRec.Add('KEEP control: an existing project is found on both opens', EndsText('\Kept.dproj', Proj(Kept, 0)) and EndsText('\Kept.dproj', Proj(Kept, 1)),
          'first=' + Proj(Kept, 0) + ' second=' + Proj(Kept, 1));
      finally
        Ctx.Free;
      end;
    end;
  finally
    Pipe.Free;
    Frames.Free;
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', (if SavedDef = '' then nil else PChar(SavedDef)));
    SetEnvironmentVariable('DRAGLINT_LSP_REINDEX_EXE', (if SavedRe = '' then nil else PChar(SavedRe)));
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170aLspProjectCreatedMidSessionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aLspProjectCreatedMidSessionTest.T1MidSessionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MidSessionCheck', ['OWN control: first open -> a context notice, no project', 'OWN: reopened after App.dproj appeared -> project App.dproj',
    'SIB control: first open -> no project', 'SIB: reopened after proj\P.dproj appeared -> project P.dproj', 'SAVE control: first open -> no project',
    'SAVE: saved (never closed) after proj3\Q.dproj appeared -> project Q.dproj', 'KEEP control: an existing project is found on both opens']);
  TDUnitX.RegisterTestFixture(TDLT170aLspProjectCreatedMidSessionTest);

end.
