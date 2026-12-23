unit DragLint.Plugin.Cmd.DisableRule;

{ 1.52 command, owned by lane DISRULE: "Disable Rule..." for the finding at the cursor --
  this line, this unit or this project (ruling B4-3, PLAN section 5 D1).

  Registered in the 1.52 command table (DragLint.Plugin.Cmd152) by the initialization
  section below; DragLint.Plugin.Editor is not edited. The command reads the rule the
  diagnostics cache holds for the caret's line, asks for the scope (three command links,
  in the D1 order) and a one-line reason, and runs the engine's own verb:
    rules disable --rule <id> --scope line|unit|project --in <F> --line <N> --reason "..." [--project <P>]
  Same engine call as the CLI, so the marker / config entry is byte-identical.
  Line scope writes a dl:ok marker into the source (all editors are saved first);
  unit and project scope write the active project's drag-lint-lint.json only.
  `rules enable` (CLI) undoes any of the three; the Lint Options dock shows the config entries. }

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.DiagnosticCache,
  DragLint.Plugin.ApplyReload,
  DragLint.Plugin.ModuleReload,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.ProcRun,
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'disable-rule';
  { A config edit or one marker: anything longer than this is hung. }
  RUN_TIMEOUT_MS = 60000;
  { The engine's answer is shown in a dialog, so only its head. }
  OUTPUT_SHOW_MAX = 800;
  { IdeChoiceDlg answers, one per scope (D1 order). }
  CHOICE_LINE    = 0;
  CHOICE_UNIT    = 1;
  CHOICE_PROJECT = 2;

resourcestring
  SScopeCaption     = 'drag-lint: Disable Rule';
  SScopeTitle       = 'Disable %s';
  SScopeText        = 'Finding on line %d of %s. Where should the rule stay silent?';
  SScopeLine        = 'Disable here (this line)';
  SScopeUnit        = 'Disable in this unit';
  SScopeProject     = 'Disable in this project';
  SScopeLineHint    = 'Writes a dl:ok marker with your reason on this line.';
  SScopeUnitHint    = 'Adds this unit to the rule''s exclude_units in the project lint config. The source is not changed.';
  SScopeProjectHint = 'Turns the rule off in the project lint config (the file the Lint Options dock saves).';

{ The caret's file and 0-based line in the top editor; False when no editor is open. }
function CaretPosition(out pFileName: string; out pLine0: Integer): Boolean;
var
  ESS: IOTAEditorServices;
  EV : IOTAEditView      ;
begin
  Result:= False;
  pFileName:= '';
  pLine0:= 0;
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if (EV = nil) or (EV.Buffer = nil) then Exit;
  pFileName:= EV.Buffer.FileName;
  pLine0:= EV.Position.Row - 1; { the diagnostics cache is 0-based }
  Result:= pFileName <> '';
end;

{ The first drag-lint rule the cache holds for the line; '' when the line has none. }
function RuleAtLine(const pFileName: string; pLine0: Integer): string;
begin
  Result:= '';
  for var D: TDragLintDiagnostic in Cache.GetForLine(pFileName, pLine0) do
    if (D.Code <> '') and SameText(Copy(D.Source, 1, Length('drag-lint')), 'drag-lint') then Exit(D.Code);
end;

{ The active project's .dproj; '' when none (the engine then walks up from the file). }
function ActiveProjectFile: string;
begin
  var P: IOTAProject:= GetActiveProject;
  Result:= if P <> nil then P.FileName else '';
end;


{ Asks for the scope with three command links; '' when cancelled. }
function AskScope(const pRule: string; pLine1: Integer; const pFileName: string): string;
begin
  { IDETHEME25: a themed VCL dialog (the native task dialog never follows a dark IDE theme). }
  case IdeChoiceDlg(SScopeCaption, Format(SScopeTitle, [pRule]), Format(SScopeText, [pLine1, ExtractFileName(pFileName)]),
    [SScopeLine, SScopeUnit, SScopeProject], [SScopeLineHint, SScopeUnitHint, SScopeProjectHint]) of
    CHOICE_LINE   : Result:= 'line';
    CHOICE_UNIT   : Result:= 'unit';
    CHOICE_PROJECT: Result:= 'project';
  else
    Result:= '';
  end;
end;

{ The engine command; a '"' in the reason becomes '''' so the quoted argument stays one argument. }
function DisableCommandLine(const pExe, pRule, pScope, pFileName: string; pLine1: Integer;
  const pReason, pProject: string): string;
begin
  Result:= Format('"%s" rules disable --rule "%s" --scope %s --in "%s" --line %d --reason "%s"',
    [pExe, pRule, pScope, pFileName, pLine1, StringReplace(pReason, '"', '''', [rfReplaceAll])]);
  if pProject <> '' then Result:= Result + Format(' --project "%s"', [pProject]);
end;

procedure InvokeDisableRule(Sender: TObject);
var
  FileName, Rule, Scope, Reason, Exe, Problem: string;
  Line0: Integer;
begin
  Problem:= '';
  Rule:= '';
  Exe:= EngineExeOrEmpty;
  if not CaretPosition(FileName, Line0) then Problem:= 'put the caret on the finding''s line in an editor first.'
  else
  begin
    Rule:= RuleAtLine(FileName, Line0);
    if Rule = '' then Problem:= Format('no drag-lint finding on line %d.', [Line0 + 1])
    else if Exe = '' then Problem:= 'no engine found.';
  end;
  if Problem <> '' then
  begin
    IdeShowMessage('drag-lint: ' + Problem);
    Exit;
  end;
  Scope:= AskScope(Rule, Line0 + 1, FileName);
  if Scope = '' then Exit;
  Reason:= '';
  if not IdeInputQuery('drag-lint: Disable ' + Rule, 'One-line reason (stored with the entry and today''s date):', Reason) then Exit;
  if Trim(Reason) = '' then
  begin
    IdeShowMessage('drag-lint: a reason is required; nothing was changed.');
    Exit;
  end;
  if Scope = 'line' then
  begin
    var MS: IOTAModuleServices;
    if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll; { the engine edits the file on disk }
  end;
  var Cmd: string:= DisableCommandLine(Exe, Rule, Scope, FileName, Line0 + 1, Trim(Reason), ActiveProjectFile);
  var Before: TDiskStamps:= OpenFileStamps([FileName]);
  { Off the main thread: the engine may take a second. The dialog runs back on the main thread
    (Synchronize, not Queue: nothing stays queued if the package unloads). }
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        RunCaptureStdout(Cmd, Output, RUN_TIMEOUT_MS);
      except
        on E: Exception do Output:= 'drag-lint: command failed: ' + E.ClassName + ': ' + E.Message;
      end;
      if Trim(Output) = '' then Output:= '(no output -- the engine produced nothing)';
      TThread.Synchronize(TThread.CurrentThread,
        procedure
        begin
          ReloadAfterRun(Before);
          IdeShowMessage(Copy(Output, 1, OUTPUT_SHOW_MAX));
        end);
    end).Start;
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'DISRULE';
  Command.ParentPath:= 'Code Quality';
  Command.AfterCaption:= 'Project Structure Rules (god-class, layering...)...';
  Command.Caption:= 'Disable Rule...';
  Command.Visible:= True;
  Command.Click:= InvokeDisableRule;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnFinding;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
