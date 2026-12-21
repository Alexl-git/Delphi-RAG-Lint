unit DragLint.Plugin.Cmd.EnumHelper;

{ 2.1 command, row F04: Enum Record Helper in the shared refactor dialog (fields -> Preview -> Apply).

  Registered in the 1.52 command table (DragLint.Plugin.Cmd152) by the initialization section below, flat under
  drag-lint > Refactor like every other refactoring; DragLint.Plugin.Editor is not edited. The dialog never saves
  anything: an Apply on a target with unsaved changes is refused (1.70 rule), so this command has no Save All.
  The old Editor.pas item (InvokeCreateEnumHelper, which calls DLSaveAllIfApply) stays until row F07 retires it; until
  then this command is registered hidden -- F07 sets ENUM_HELPER_VISIBLE to True and removes the old item in the same
  commit, so the menu never holds two captions. }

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
  DragLint.Plugin.EnumHelperSpec,
  DRagLint.Core.ThreadJoin;

const
  COMMAND_ID = 'create-enum-helper';
  { F07 flips this when it removes the old Editor.pas item. }
  ENUM_HELPER_VISIBLE = False;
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
      TThread.Synchronize(TThread.CurrentThread,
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
    ShowMessage('drag-lint: ' + WhyNot);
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
  Command.AfterCaption:= 'Safe Delete Symbol...';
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
