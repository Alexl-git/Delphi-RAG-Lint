unit DragLint.Plugin.Cmd.OwnRule;

/// <summary>Menu command drag-lint > Rules > New Rule from a Query: opens the Own rules page of the DL Console on the active project.</summary>
/// <remarks>Registered in the command table (DragLint.Plugin.Cmd152) by the initialization section; DragLint.Plugin.Editor is not
/// edited. The page itself, light / dark and scaling are those of the console; a console that is open already is used.</remarks>

interface

/// <summary>The command line of the console for this command.</summary>
/// <param name="pEngine">Full path of drag-lint.exe.</param>
/// <param name="pProject">The active project; '' = the console opens its last one.</param>
/// <returns>The parameters, without the switches for the theme.</returns>
function OwnRuleArgs(const pEngine, pProject: string): string;

implementation

uses
  System.SysUtils,
  Winapi.ShellAPI,
  Winapi.Windows,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.ThemeHook;

const
  CONSOLE_EXE = 'dl-console.exe';

function OwnRuleArgs(const pEngine, pProject: string): string;
begin
  Result:= Format('--engine "%s"', [pEngine]);
  if pProject <> '' then Result:= Result + Format(' --project "%s"', [pProject]);
  Result:= Result + ' --show rule-check';
end;

procedure InvokeOwnRule(Sender: TObject);
begin
  var Engine: string:= EngineExeOrEmpty;
  var Console: string:= ExtractFilePath(Engine) + CONSOLE_EXE;
  if (Engine = '') or not FileExists(Console) then
  begin
    IdeShowMessage(CONSOLE_EXE + ' not found beside the engine (' + Console + ').');
    Exit;
  end;
  ShellExecute(0, 'open', PChar(Console), PChar(OwnRuleArgs(Engine, GetActiveProjectFilePath) + ThemeLaunchArgs), nil, SW_SHOWNORMAL);  // dl:ok unsafe-shellexecute@9d0c -- REVIEWED 2026-12-25 QRULE29-B: starts dl-console.exe beside the engine; the parameters are the engine path, the active project and the theme switches, each quoted, no typed text
end;

procedure RegisterCommand;
begin
  var Command: TCmd152Command:= Default(TCmd152Command);
  Command.Id:= 'own-rule';
  Command.OwnerLane:= 'QRULE29-B';
  Command.ParentPath:= 'Rules';
  Command.Caption:= 'New Rule from a Query...';
  Command.Visible:= True;
  Command.Click:= InvokeOwnRule;
  Command.Surfaces:= [csMainMenu];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.