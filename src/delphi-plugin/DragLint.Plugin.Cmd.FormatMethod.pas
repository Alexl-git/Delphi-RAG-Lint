unit DragLint.Plugin.Cmd.FormatMethod;

{ drag-lint 2.12, lane FMT312: formats the method at the cursor in the editor buffer. The engine reads a copy of the buffer, so the unit need
  not be saved, and the answer is ONE undoable replacement: Ctrl+Z takes it back. The file on disk is not touched. The menu entry is
  registered in the command table (DragLint.Plugin.Cmd152); DragLint.Plugin.Keyboard binds the shortcut. }

interface

/// <summary>Formats the method at the cursor of the top editor.</summary>
/// <param name="pSender">Not used; the signature of a menu entry.</param>
/// <remarks>Main thread only. Returns at once; the buffer changes when the engine has answered, and only when it is still the text
/// that was sent.</remarks>
procedure InvokeFormatMethod(pSender: TObject);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  ToolsAPI,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.CliAsync,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.MethodEdit,
  DragLint.Plugin.ThemeHook;

const
  COMMAND_ID = 'format-method';
  TITLE = 'drag-lint: ';
  READ_CHUNK = 16384; { bytes of one IOTAEditReader.GetText call }

function TopBuffer(out pView: IOTAEditView): IOTAEditBuffer;
var
  Services: IOTAEditorServices;
begin
  Result:= nil;
  pView:= nil;
  if not Supports(BorlandIDEServices, IOTAEditorServices, Services) then Exit;
  pView:= Services.TopView;
  if pView <> nil then Result:= pView.Buffer;
end;

function BytesOf(const pBuffer: IOTAEditBuffer): TBytes;
var
  Chunk: array[0..READ_CHUNK - 1] of AnsiChar;
begin
  Result:= nil;
  var Reader: IOTAEditReader:= pBuffer.CreateReader;
  repeat
    var Old: Integer:= Length(Result);
    var Count: Integer:= Reader.GetText(Old, Chunk, SizeOf(Chunk));
    if Count <= 0 then Break;
    SetLength(Result, Old + Count);
    Move(Chunk[0], Result[Old], Count);
  until False;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((pA = nil) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

{ '' = done, else the reason for the user. }
function Replaced(const pBuffer: IOTAEditBuffer; const pSent: TBytes; const pAnswer: string): string;
var
  Edit: TMethodEdit;
begin
  Result:= MethodEditOf(pSent, pAnswer, Edit);
  if Result <> '' then Exit;
  if not SameBytes(BytesOf(pBuffer), pSent) then Exit('The unit was changed while the method was formatted. Nothing was changed; try again.');
  if pBuffer.IsReadOnly then Exit('The unit is read-only in the editor.');
  var Writer: IOTAEditWriter:= pBuffer.CreateUndoableWriter;
  Writer.CopyTo(Edit.Start);
  Writer.DeleteTo(Edit.Finish);
  Writer.Insert(PAnsiChar(Edit.NewText));
end;

procedure InvokeFormatMethod(pSender: TObject);
var
  View: IOTAEditView;
begin
  var Buffer: IOTAEditBuffer:= TopBuffer(View);
  if Buffer = nil then
  begin
    IdeShowMessage(TITLE + 'open a unit and put the cursor into a method first.');
    Exit;
  end;
  var Exe: string:= EngineExeOrEmpty;
  if Exe = '' then
  begin
    IdeShowMessage(TITLE + ENGINE_NOT_FOUND_MSG);
    Exit;
  end;
  var FileName: string:= Buffer.FileName;
  var Sent: TBytes:= BytesOf(Buffer);
  var Copied: string:= TPath.Combine(TPath.GetTempPath, 'drag-lint-method-' + TGUID.NewGuid.ToString.Trim(['{', '}']) + '.pas');
  TFile.WriteAllBytes(Copied, CopyOfBuffer(Sent));
  RunCliAsync(Format('"%s" format-method --in "%s" --file-name "%s" --line %d --json', [Exe, Copied, FileName, View.CursorPos.Line]),
    procedure(pExit: Integer; const pOutput: string)
    var
      Now: IOTAEditView;
    begin
      DeleteFile(Copied);
      { the unit may be closed by now, and its buffer with it }
      var Target: IOTAEditBuffer:= TopBuffer(Now);
      var Reason: string:= if (Target = nil) or not SameText(Target.FileName, FileName)
        then 'Another unit is in front now. Nothing was changed; try again.'
        else Replaced(Target, Sent, pOutput);
      if Reason <> '' then IdeShowMessage(TITLE + Reason)
      else Now.Paint;
    end);
end;

procedure RegisterCommand;
var
  Command: TCmd152Command;
begin
  Command.Id:= COMMAND_ID;
  Command.OwnerLane:= 'FMT312';
  Command.ParentPath:= '';
  Command.AfterCaption:= 'Show Structure';
  Command.Caption:= 'Format This Method (Ctrl+Alt+O)';
  Command.Visible:= True;
  Command.Click:= InvokeFormatMethod;
  Command.Surfaces:= [csMainMenu, csEditorContext];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

initialization
  RegisterCommand;

end.
