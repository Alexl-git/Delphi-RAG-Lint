unit DragLint.Plugin.EditorBarGuard;
{ IDECLOSE29. RAD Studio 13 can destroy the window of the editor's status bar while it paints that status bar:

    TStatusBarStyleHook.Paint -> TEditWindow.StatusBarDrawPanel -> TEditView.DrawPanel (moves a tool bar)
      -> AlignControls -> TCustomStatusBar.SetBounds -> ValidateSizeGrip -> RecreateWnd -> WM_DESTROY
      -> TStyleEngine.DoRemoveControl frees the style hook whose Paint is still running.

  Back in Paint the hook reads its own freed memory: an access violation in the VCL package (offset E44ED) when the first
  unit opens. The status bar keeps the temporary canvas of that paint, already freed, as its own FCanvas. When the IDE
  closes, the status bar frees it a second time; whoever got that memory in the meantime loses it, and the IDE may end
  with an EInvalidPointer in the RTL package. Both happen without any plug-in too.

  This unit does not touch the IDE's code: it waits. While a guarded status bar paints, a request to recreate its window
  is kept and carried out as soon as the paint is over. VCL only, no ToolsAPI, so a test can compile it. }

interface

uses
  Vcl.ComCtrls
  ;

const
  /// <summary>Environment variable; the value 0 leaves the editor's status bar unguarded.</summary>
  EDITOR_BAR_GUARD_ENV = 'DRAGLINT_STATUSBAR_GUARD';

/// <summary>Keeps the window of pBar alive while it paints: a recreate that is asked for during a paint is done right after it.</summary>
/// <param name="pBar">The status bar of an editor window; nil and a bar that is guarded already are ignored.</param>
/// <param name="pSwitchedOn">The setting GuardEditorStatusBar of the plugin; False leaves the bar alone.</param>
/// <remarks>Main thread only. The bar keeps its owner; the guard goes away with the bar or with UnguardEditorBars.
/// Does nothing when the environment variable DRAGLINT_STATUSBAR_GUARD is 0.</remarks>
procedure GuardEditorBar(pBar: TStatusBar; pSwitchedOn: Boolean);

/// <summary>Gives every guarded status bar its own window procedure back. Safe to call more than once.</summary>
/// <remarks>Main thread only; called before the plugin's code is unloaded. A bar whose window procedure somebody else
/// replaced after the guard cannot be given back; its guard is logged and left alone.</remarks>
procedure UnguardEditorBars;

/// <summary>How many window recreations were moved behind a paint since the plugin was loaded.</summary>
/// <returns>0 when the IDE never asked for one during a paint.</returns>
function EditorBarRecreatesDeferred: Integer;  // dl:ok unused-public-symbol@0bfd -- REVIEWED 2026-12-26 IDECLOSE29: public for area v290ideclose29, which the plugin's index does not hold

implementation

uses
  System.Classes
  , System.Generics.Collections
  , System.SysUtils
  , Winapi.Messages
  , Vcl.Controls
  , DragLint.Plugin.Telemetry
  ;

type
  TEditorBarGuard = class(TComponent)
  private
    FBar    : TStatusBar;
    FOldProc: TWndMethod;
    FPaints : Integer; { depth of WM_PAINT handling }
    FPending: Boolean; { a recreate was asked for during the paint }
    procedure BarWndProc(var pMessage: TMessage);
    function GiveBack: Boolean;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(pBar: TStatusBar); reintroduce;
  end;

var
  GGuards  : TObjectList<TEditorBarGuard> = nil;
  GDeferred: Integer                      = 0;

constructor TEditorBarGuard.Create(pBar: TStatusBar);
begin
  inherited Create(nil);
  FBar:= pBar;
  FOldProc:= pBar.WindowProc;
  pBar.FreeNotification(Self);
  pBar.WindowProc:= BarWndProc;
end;

procedure TEditorBarGuard.BarWndProc(var pMessage: TMessage);
begin
  if (pMessage.Msg = CM_RECREATEWND) and (FPaints > 0) then
  begin
    FPending:= True;
    Exit;
  end;
  if pMessage.Msg <> WM_PAINT then
  begin
    FOldProc(pMessage);
    Exit;
  end;
  Inc(FPaints);
  try
    FOldProc(pMessage);
  finally
    Dec(FPaints);
  end;
  if (FPaints > 0) or not FPending or (FBar = nil) then Exit; { nil: the paint freed the bar }
  FPending:= False;
  Inc(GDeferred);
  DLT('editorbar', 'recreate asked for during a paint, done after it (#' + IntToStr(GDeferred) + ')');
  FBar.Perform(CM_RECREATEWND, 0, 0);
end;

procedure TEditorBarGuard.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  { Sent by TComponent.Destroy: the bar's window is gone, no message can arrive any more. }
  if (Operation = opRemove) and (AComponent = FBar) then FBar:= nil;
end;

function TEditorBarGuard.GiveBack: Boolean;
begin
  if FBar = nil then Exit(True);
  var Now: TWndMethod:= FBar.WindowProc;
  Result:= (TMethod(Now).Code = @TEditorBarGuard.BarWndProc) and (TMethod(Now).Data = Pointer(Self));
  if not Result then Exit;
  FBar.WindowProc:= FOldProc;
  FBar.RemoveFreeNotification(Self);
  FBar:= nil;
end;

procedure GuardEditorBar(pBar: TStatusBar; pSwitchedOn: Boolean);
begin
  if not pSwitchedOn or (pBar = nil) or (csDestroying in pBar.ComponentState) then Exit;
  if GetEnvironmentVariable(EDITOR_BAR_GUARD_ENV) = '0' then Exit;
  if GGuards = nil then GGuards:= TObjectList<TEditorBarGuard>.Create(True);
  for var i:= GGuards.Count - 1 downto 0 do
  begin
    if GGuards[i].FBar = pBar then Exit;
    if GGuards[i].FBar = nil then GGuards.Delete(i);
  end;
  GGuards.Add(TEditorBarGuard.Create(pBar));
end;

procedure UnguardEditorBars;
begin
  if GGuards = nil then Exit;
  for var Guard in GGuards do
    if not Guard.GiveBack then
    begin
      GGuards.OwnsObjects:= False; { somebody still calls into this guard: it must outlive the list }
      DLT('editorbar', 'a status bar has another window procedure on top; its guard stays');
    end;
  FreeAndNil(GGuards);
end;

function EditorBarRecreatesDeferred: Integer;
begin
  Result:= GDeferred;
end;

initialization

finalization
  UnguardEditorBars;

end.