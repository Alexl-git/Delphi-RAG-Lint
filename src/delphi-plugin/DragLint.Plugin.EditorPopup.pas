unit DragLint.Plugin.EditorPopup;

{ IDEDPI28 (2.8): where a pop-up of an editor command opens. A command can come from the keyboard while the pointer rests on another
  monitor; the pop-up belongs to the monitor of the editor then, not to that of the pointer. }

interface

uses
  System.Types
  ;

/// <summary>The top left corner for a pop-up of the active editor.</summary>
/// <param name="pBelow">Distance below the pointer, in pixels at 96 dpi.</param>
/// <returns>Below the pointer when the pointer is on the monitor of the editor; else under the caret, or the top left corner of the
/// editor when the caret is scrolled away. Screen pixels, negative left of or above the main monitor.</returns>
/// <remarks>Main thread only. Without an editor: below the pointer.</remarks>
function EditorPopupPoint(pBelow: Integer): TPoint;

implementation

uses
  System.SysUtils
  , System.Math
  , Winapi.Windows
  , Winapi.MultiMon
  , Vcl.Controls
  , Vcl.Forms
  , ToolsAPI
  , ToolsAPI.Editor
  , DragLint.Plugin.WindowFit
  ;

{ The point under the caret, in the client area of the editor; its top left corner when the caret line is not on screen. }
function CaretPoint(const pServices: INTACodeEditorServices; pEditor: TWinControl): TPoint;
begin
  Result:= Point(0, 0);
  var View: IOTAEditView:= pServices.GetViewForEditor(pEditor);
  var State: INTACodeEditorState:= pServices.EditorState[pEditor];
  if not Assigned(View) or not Assigned(State) then Exit;
  var Caret: TOTAEditPos:= View.CursorPos;
  if not State.IsLogicalLineVisible(Caret.Line) then Exit;
  var Line: INTACodeEditorLineState:= State.LogicalLineState[Caret.Line];
  if not Assigned(Line) then Exit;
  Result:= Point(Line.CodeRect.Left + (Max(0, Caret.Col - State.LeftColumn) * State.CharWidth), Line.CodeRect.Bottom);
end;

function EditorPopupPoint(pBelow: Integer): TPoint;
var
  Services: INTACodeEditorServices;
begin
  var Pointer: TPoint;
  GetCursorPos(Pointer);
  Result:= Point(Pointer.X, Pointer.Y + MulDiv(pBelow, PPIAt(Pointer), Screen.DefaultPixelsPerInch));
  if not Supports(BorlandIDEServices, INTACodeEditorServices, Services) then Exit;
  var Editor: TWinControl:= Services.TopEditor;
  if not Assigned(Editor) or not Editor.HandleAllocated then Exit;
  if MonitorFromWindow(Editor.Handle, MONITOR_DEFAULTTONEAREST) = MonitorFromPoint(Pointer, MONITOR_DEFAULTTONEAREST) then Exit;
  Result:= Editor.ClientToScreen(CaretPoint(Services, Editor));
end;

end.
