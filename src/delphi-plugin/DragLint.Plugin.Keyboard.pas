unit DragLint.Plugin.Keyboard;

{ Keystroke bindings for the drag-lint IDE plugin.
  Registers Ctrl+Alt+H/C/S/D/... via IOTAKeyboardServices.AddKeyboardBinding.
  Each binding checks the corresponding Enable* setting before dispatching
  to the matching Invoke* procedure in DragLint.Plugin.Editor.

  Circular-uses note: Editor's implementation uses this unit (to call
  Register/Unregister), and this unit's implementation uses Editor (to call
  Invoke*).  Delphi allows mutual implementation-section references.

  TKeyBindingProc is "of object", so key handlers must be methods of the
  binding object itself, not plain procedures.

  Ctrl+Alt+M (Extract Method) is the one exception: it is self-contained in
  this unit rather than delegating to DragLint.Plugin.Editor, because it
  needs OTAPI selection-block access and a preview-dialog round trip that
  Editor.pas does not otherwise expose. It calls
  DragLint.Plugin.RefactorForm.ShowExtractMethodDialog directly. }

interface

/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: Supports</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterDragLintKeystrokes;
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.UnregisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: Supports</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure UnregisterDragLintKeystrokes;

implementation

uses
  System.SysUtils
  , System.Classes
  , Vcl.Menus
  , Vcl.Dialogs
  , Winapi.Windows
  , ToolsAPI
  , DragLint.Plugin.Settings
  , DragLint.Plugin.Editor
  , DragLint.Plugin.EditViewNotifier
  , DragLint.Plugin.RefactorForm
  , DragLint.Plugin.Telemetry
  , DragLint.Plugin.ExeResolver
  , DRagLint.Core.ThreadJoin { v1.63 SHUT2: QueueOwned / ForceQueueOwned (withdrawn at unload) }
  ;

{ Forward decl: ExtractMethodKey (declared below, before InvokeExtractMethod's
  own definition further down this implementation section) calls it. }
procedure InvokeExtractMethod; forward;

{ ---- IOTAKeyboardBinding implementation ---- }

type
  TDragLintKeyboardBinding = class(TInterfacedObject, IOTAKeyboardBinding)
    public
      { IOTANotifier stubs (required by IOTAKeyboardBinding's parent interface) }
      procedure AfterSave;
      procedure BeforeSave;
      procedure Destroyed;
      procedure Modified;
      { IOTAKeyboardBinding }
      procedure BindKeyboard(const BindingServices: IOTAKeyBindingServices);
      function GetBindingType: TBindingType;
      function GetDisplayName: string;
      function GetName       : string;
      { Key handler methods (TKeyBindingProc = procedure(...) of object) }
      procedure HoverKey       (const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure CompletionKey  (const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure SignatureKey   (const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure DiagnosticsKey (const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure RenameKey      (const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure ExtractMethodKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure InlineInfoKey  (const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure FindUsagesKey  (const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure SymbolSearchKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure QuickFixUsesKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure ReverseCallTreeKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
      procedure ButterflyKey  (const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
  end;

  { IOTANotifier stubs }

procedure TDragLintKeyboardBinding.AfterSave;
begin
end;

procedure TDragLintKeyboardBinding.BeforeSave;
begin
end;

procedure TDragLintKeyboardBinding.Destroyed;
begin
end;

procedure TDragLintKeyboardBinding.Modified;
begin
end;

{ IOTAKeyboardBinding }

procedure TDragLintKeyboardBinding.BindKeyboard( const BindingServices: IOTAKeyBindingServices);
begin
  BindingServices.AddKeyBinding( [ShortCut(Ord('H'), [ssCtrl, ssAlt])], HoverKey       , nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('C'), [ssCtrl, ssAlt])], CompletionKey  , nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('S'), [ssCtrl, ssAlt])], SignatureKey   , nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('D'), [ssCtrl, ssAlt])], DiagnosticsKey , nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('R'), [ssCtrl, ssAlt])], RenameKey      , nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('M'), [ssCtrl, ssAlt])], ExtractMethodKey, nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('I'), [ssCtrl, ssAlt])], InlineInfoKey  , nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('F'), [ssCtrl, ssAlt])], FindUsagesKey  , nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('T'), [ssCtrl, ssAlt])], SymbolSearchKey, nil);
  BindingServices.AddKeyBinding( [ShortCut(Ord('U'), [ssCtrl, ssAlt])], QuickFixUsesKey, nil);
  { Batch E Task 3a: fast access to the reverse call tree (Messages window),
    without going through the top drag-lint menu. }
  BindingServices.AddKeyBinding( [ShortCut(Ord('K'), [ssCtrl, ssAlt])], ReverseCallTreeKey, nil);
  { Batch F: fast access to the butterfly call graph (callers + callees). }
  BindingServices.AddKeyBinding( [ShortCut(Ord('B'), [ssCtrl, ssAlt])], ButterflyKey, nil);
end;

function TDragLintKeyboardBinding.GetBindingType: TBindingType;
begin
  Result:= btPartial;
end;

function TDragLintKeyboardBinding.GetDisplayName: string;
begin
  Result:= 'drag-lint Keybindings';
end;

function TDragLintKeyboardBinding.GetName: string;
begin
  Result:= 'DragLint.KeyboardBinding';
end;

{ Key handlers -- check Enable* settings, then dispatch to Editor.Invoke* }

procedure TDragLintKeyboardBinding.HoverKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  if not LoadSettings.EnableHover then Exit;
  InvokeHover(nil);
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.CompletionKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  if not LoadSettings.EnableCompletion then Exit;
  InvokeCompletion(nil);
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.SignatureKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  if not LoadSettings.EnableSignature then Exit;
  InvokeSignatureHelp(nil);
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.DiagnosticsKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  if not LoadSettings.EnableDiagnostics then Exit;
  InvokeDiagnostics(nil);
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.RenameKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  InvokeRename(nil);
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.ExtractMethodKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  InvokeExtractMethod;
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.InlineInfoKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  if not LoadSettings.EnableInlineMarkers then Exit;
  InvokeInlineInfo;
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.FindUsagesKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  InvokeFindUsages(nil);
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.SymbolSearchKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  InvokeSymbolSearch(nil);
  BindingResult:= krHandled;
end;

procedure TDragLintKeyboardBinding.QuickFixUsesKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  InvokeQuickFixUses(nil);
  BindingResult:= krHandled;
end;

{ Batch E Task 3a: Ctrl+Alt+K -- reverse call tree for the symbol under the
  cursor, posted as clickable nodes into the IDE Messages window. Mirrors
  RenameKey: no Enable* gate (there is no dedicated setting for this action). }
procedure TDragLintKeyboardBinding.ReverseCallTreeKey(const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult);
begin
  InvokeReverseCallTreeMessages(nil);
  BindingResult:= krHandled;
end;

{ Batch F: Ctrl+Alt+B -- butterfly call graph for the symbol under the caret. }
procedure TDragLintKeyboardBinding.ButterflyKey(const Context: IOTAKeyContext;
  KeyCode: TShortcut; var BindingResult: TKeyBindingResult);
begin
  InvokeButterfly(nil);
  BindingResult:= krHandled;
end;

{ ---- Extract Method (Ctrl+Alt+M) ---- }

function DLExtractMethodExe: string;
begin
  Result:= EngineExeOrEmpty;
end;

/// <summary>Ctrl+Alt+M handler. Reads the active IOTAEditView's non-empty
/// selection block and file name, saves the active module (the CLI reads
/// the file from disk), then opens the Extract Method preview dialog
/// (name prompt -&gt; dry-run preview -&gt; apply). On a successful apply the
/// module is closed and reopened so the IDE picks up the CLI's edits from
/// disk instead of showing the stale in-memory buffer.</summary>
/// <remarks>Shows a message and returns without opening the dialog if there
/// is no active editor view or the selection is empty (mirrors InvokeRename's
/// "no active editor view" guard in DragLint.Plugin.Editor). Call from the
/// main IDE thread only (creates a modal VCL form).</remarks>
procedure InvokeExtractMethod;
var
  ESS      : IOTAEditorServices ;
  MS       : IOTAModuleServices ;
  EditView : IOTAEditView       ;
  Block    : IOTAEditBlock      ;
  FilePath : string             ;
  FromLine : Integer            ;
  ToLine   : Integer            ;
  ExePath  : string             ;
  Applied  : Boolean            ;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then
  begin
    ShowMessage('drag-lint: no editor services available');
    Exit;
  end;
  EditView:= ESS.TopView;
  if EditView = nil then
  begin
    ShowMessage('drag-lint: no active editor view');
    Exit;
  end;
  FilePath:= EditView.Buffer.FileName;
  if FilePath = '' then
  begin
    ShowMessage('drag-lint: active buffer has no file name');
    Exit;
  end;

  { Selection read: IOTAEditBlock rows are 1-based, matching --from-line/
    --to-line's contract. IsValid/Size = 0 both mean "no real selection". }
  Block:= EditView.Block;
  if (Block = nil) or not Block.IsValid or (Block.Size <= 0) then
  begin
    ShowMessage('drag-lint: select a run of statements first (Ctrl+Alt+M needs a non-empty selection).');
    Exit;
  end;
  FromLine:= Block.StartingRow;
  ToLine  := Block.EndingRow;
  { A selection ending at column 1 of ToLine does not actually include any
    text on that line (e.g. a whole-line selection made by dragging to the
    start of the next line) -- treat it as ending on the previous line, same
    convention editors use when reporting "lines selected". }
  if (ToLine > FromLine) and (Block.EndingColumn <= 1) then Dec(ToLine);

  { Save so the on-disk file matches the editor before the CLI reads it
    (same rule InvokeGenerateFormsCsv/InvokeUsesFix/etc. follow in Editor.pas). }
  if Supports(BorlandIDEServices, IOTAModuleServices, MS) then MS.SaveAll;

  ExePath:= DLExtractMethodExe;
  if ExePath = '' then
  begin
    ShowMessage('drag-lint: ' + ENGINE_NOT_FOUND_MSG);
    Exit;
  end;

  Applied:= ShowExtractMethodDialog(FilePath, FromLine, ToLine, ExePath);

  if Applied then
  begin
    { Reload from disk -- DEFERRED past the key-binding unwind, via the OTAPI
      reload primitive IOTAModule.Refresh(ForceRefresh) ("Reloads the
      file/project from disk" -- ToolsAPI.pas, IOTAModule).

      Do NOT call CloseModule/OpenModule here: this procedure runs inside the
      editor control's own key dispatch (TCustomEditControl.DoKeyDown is still
      on the stack beneath us) and that dispatch still holds references into
      the active module's edit buffer/edit source. Destroying the module's
      buffers from this callback leaves a dangling TEditSource refcount and
      closes the tab -- confirmed by a live-IDE crash during the manual smoke
      ("Instance of Class TEditSource Has dangling reference count of 1",
      stack: TCodeIDocModule.CloseModule <- InvokeExtractMethod <- ... <-
      TCustomEditControl.DoKeyDown).

      TThread.ForceQueue runs the refresh on the main thread AFTER the
      keystroke has returned to the message loop. The closure captures ONLY
      the FilePath string -- no OTAPI interface reference may outlive this
      callback; the module is re-resolved inside the queued proc. Exceptions
      are swallowed into the plugin log (a queued proc must never throw into
      the IDE message loop). }
    ForceQueueOwned(
      procedure
      var
        QMS : IOTAModuleServices;
        QMod: IOTAModule        ;
      begin
        try
          if not Supports(BorlandIDEServices, IOTAModuleServices, QMS) then Exit;
          QMod:= QMS.FindModule(FilePath);
          if QMod <> nil then QMod.Refresh(True);
        except
          on E: Exception do DLT('extract-method', 'deferred Refresh failed: ' + E.ClassName + ': ' + E.Message);
        end; // try
      end);
  end;
end; // procedure

{ ---- register / unregister ---- }

var
  GBindingIndex: Integer                  = -1                  ;
  GBinding     : TDragLintKeyboardBinding = nil;

procedure RegisterDragLintKeystrokes;
var
  KS: IOTAKeyboardServices;
begin
  if not Supports(BorlandIDEServices, IOTAKeyboardServices, KS) then Exit;
  GBinding:= TDragLintKeyboardBinding.Create;
  GBindingIndex:= KS.AddKeyboardBinding(GBinding);
  DLExtractMethodHandler:= InvokeExtractMethod;
end;

procedure UnregisterDragLintKeystrokes;
var
  KS: IOTAKeyboardServices;
begin
  DLExtractMethodHandler:= nil;
  if GBindingIndex < 0 then Exit;
  if Supports(BorlandIDEServices, IOTAKeyboardServices, KS) then KS.RemoveKeyboardBinding(GBindingIndex);
  GBindingIndex:= -1;
  GBinding:= nil;
end;

end.
