unit DragLint.Plugin.Cmd.Unwith;

{ 2.1 command, owned by lane F11: Refactor > Remove with Statement...

  Registered in the command table (DragLint.Plugin.Cmd152) by the initialization section below;
  DragLint.Plugin.Editor is not edited. Opens the shared refactor dialog (DragLint.Plugin.RefactorDialogIde)
  on `drag-lint unwith --db <project index> --project <active .dproj>` with three fields: the unit
  (prefilled with the one in the top editor), the line of the with (prefilled when the caret line holds one)
  and the platform library index. Preview shows the hunks the compile-gated rewrite would write
  (--preview-json); Apply runs the preview's apply_cmd. Nothing is saved behind the user's back: an unsaved
  target refuses Apply (1.70 rule). The pure half is DragLint.Plugin.UnwithSpec (DLTester area v210f11). }

interface

implementation

uses
  System.SysUtils,
  Vcl.Dialogs,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.Editor,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialogIde,
  DragLint.Plugin.UnwithSpec,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'unwith';
  { The caret line is only read to see whether it holds a with. }
  LINE_READ_MAX = 512;

{ The text of the 1-based line pLine in the top editor view (ANSI, cut at LINE_READ_MAX); '' when unreadable. }
function ViewLineText(const pView: IOTAEditView; pLine: Integer): string;
var
  Buf    : AnsiString;
  CharPos: TOTACharPos;
begin
  Result:= '';
  if (pView.Buffer = nil) or (pLine < 1) then Exit;
  var Reader: IOTAEditReader:= pView.Buffer.CreateReader;
  SetLength(Buf, LINE_READ_MAX);
  CharPos.CharIndex:= 0;
  CharPos.Line:= pLine;
  var Start: Integer:= pView.CharPosToPos(CharPos);
  var Got: Integer:= Reader.GetText(Start, PAnsiChar(Buf), LINE_READ_MAX);
  SetLength(Buf, Got);
  var Text: string:= string(Buf);
  var Eol: Integer:= Pos(#10, Text);
  if Eol = 0 then Eol:= Pos(#13, Text);
  Result:= if Eol > 0 then Copy(Text, 1, Eol - 1) else Text;
end;

procedure InvokeUnwith(Sender: TObject);
var
  Spec    : TRefactorDialogSpec;
  WhyNot  : string             ;
  FileName: string             ;
  Line    : Integer            ;
  LineText: string             ;
begin
  if not NewIdeRefactorSpec('Remove with Statement', 'unwith', Spec, WhyNot) then
  begin
    IdeShowMessage('drag-lint: ' + WhyNot);
    Exit;
  end;
  var Project: IOTAProject:= GetActiveProject;
  if (Project = nil) or (Project.FileName = '') then
  begin
    IdeShowMessage('drag-lint: Remove with Statement: no active project -- Apply builds it as the compile gate.');
    Exit;
  end;
  FileName:= '';
  Line:= 0;
  LineText:= '';
  var ESS: IOTAEditorServices;
  if Supports(BorlandIDEServices, IOTAEditorServices, ESS) and (ESS.TopView <> nil) and (ESS.TopView.Buffer <> nil) then
  begin
    FileName:= ESS.TopView.Buffer.FileName;
    Line:= ESS.TopView.CursorPos.Line;
    LineText:= ViewLineText(ESS.TopView, Line);
  end;
  Spec.FixedArgs:= UnwithFixedArgs(Spec.FixedArgs[1], Project.FileName);
  Spec.Fields:= UnwithFields(FileName, Line, LineText, DLLibraryDb);
  ShowIdeRefactorDialog(Spec);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'F11';
  Command.ParentPath:= 'Refactor';
  Command.AfterCaption:= 'Narrow Parameter Type...';  { owner order (v210f07 OWNER_ORDER): one anchor per item, a chain }
  Command.Caption:= 'Remove with Statement...';
  Command.Visible:= True;
  Command.Click:= InvokeUnwith;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
