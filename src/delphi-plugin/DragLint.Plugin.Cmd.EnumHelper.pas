unit DragLint.Plugin.Cmd.EnumHelper;

{ 2.1 command, row F04: Enum Record Helper in the shared refactor dialog (fields -> Preview -> Apply).

  Registered in the 1.52 command table (DragLint.Plugin.Cmd152) by the initialization section below, flat under
  drag-lint > Refactor like every other refactoring. The dialog never saves
  anything: an Apply on a target with unsaved changes is refused (1.70 rule), so this command has no Save All.
  Row F07 retired the old Editor.pas item (InvokeCreateEnumHelper, which called DLSaveAllIfApply) and made this command
  visible in the same commit, so the menu never holds two captions. }

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Dialogs,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.Editor,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.SymbolRow,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.EnumHelperSpec,  // dl:ok uses-global-census@9a5b -- REVIEWED 2026-12-21 INT21: uses the unit only for its constants; nothing to move
  DRagLint.Core.ThreadJoin,
  DragLint.Plugin.MessageLoop,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'create-enum-helper';
  { Row F07 made this visible when it removed the old Editor.pas item. }
  ENUM_HELPER_VISIBLE = True;
  PREFILL_TIMEOUT_MS = 15000;

{ The qualified name of the identifier at the caret: one `query --name <id> --exact --json` off the main thread,
  the bare identifier when the name is ambiguous or unknown (the user edits the field). }
procedure PrefillQNameThen(const pExe, pDb: string; const pNext: TProc<string>);
var
  Ident: string;
begin
  Ident:= IdentifierAtCursor;
  if (Ident = '') or (pDb = '') or not FileExists(pDb) then
  begin
    pNext(Ident);
    Exit;
  end;
  var Cmd: string:= Format('"%s" query --name "%s" --exact --json --db "%s"', [pExe, Ident, pDb]);
  CreateOwnedAnonymousThread(
    procedure
    var
      Output: string;
    begin
      Output:= '';
      try
        RunCaptureStdout(Cmd, Output, PREFILL_TIMEOUT_MS);
      except
        on Exception do Output:= '';
      end;
      var Q: string:= ParseUniqueQName(Output);
      RunInMessageLoopFromThread(
        procedure
        begin
          pNext(if Q <> '' then Q else Ident);
        end);
    end).Start;
end;

procedure InvokeEnumHelper(Sender: TObject);
var
  Spec  : TRefactorDialogSpec;
  WhyNot: string;
begin
  if not NewIdeRefactorSpec('Enum Record Helper', ENUM_HELPER_VERB, Spec, WhyNot) then
  begin
    IdeShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  var Exe: string:= Spec.ExePath;
  var Db: string:= Spec.FixedArgs[High(Spec.FixedArgs)];
  PrefillQNameThen(Exe, Db,
    procedure(pQName: string)
    begin
      Spec.Fields:= EnumHelperFields(pQName);
      ShowIdeRefactorDialog(Spec);
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F04';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Convert Public Field to Property at Cursor';
  Command.Caption:= 'Enum Record Helper (symbol)...';
  Command.Visible:= ENUM_HELPER_VISIBLE;
  Command.Click:= InvokeEnumHelper;
  Command.Surfaces:= [csMainMenu];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
