unit DragLint.Plugin.SignatureForm;

{ Borderless signature-help popup for drag-lint LSP signatureHelp results.
  Auto-closes on ESC key, deactivation (click outside), or a 30-second timer.
  Call ShowDragLintSignature() from the main thread only. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.JSON
  , Vcl.Forms
  , Vcl.Controls
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , Vcl.Graphics
  , Winapi.Windows
  , Winapi.Messages
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.SignatureForm.ShowDragLintSignature (DragLint.Plugin.SignatureForm.pas)</para>
  /// <para>Used in units: DragLint.Plugin.SignatureForm</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintSignatureForm = class(TForm)
    private
      FLabel     : TLabel;
      FCloseTimer: TTimer;
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <param name="Key"><!-- drag-lint:auto type -->var Word</param>
      /// <param name="Shift"><!-- drag-lint:auto type -->TShiftState</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create (DragLint.Plugin.SignatureForm.pas)</para>
      /// <para>Mutates: Key (var)</para>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Deactivate"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.DoClose"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.HandleTimerTick"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.ShowSignature"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create (DragLint.Plugin.SignatureForm.pas)</para>
      /// <para>Reads: FCloseTimer</para>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Deactivate"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.DoClose"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.FormKeyDown"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.ShowSignature"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleTimerTick(Sender: TObject);
    protected
      /// <param name="Action"><!-- drag-lint:auto type -->var TCloseAction</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Mutates: Action (var)</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Deactivate"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.FormKeyDown"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.HandleTimerTick"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.ShowSignature"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoClose(var Action: TCloseAction); override;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.DoClose"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.FormKeyDown"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.HandleTimerTick"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.ShowSignature"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Deactivate; override;
    public
      /// <summary>Builds the hint window, themed, without showing it.</summary>
      /// <param name="AOwner">The owner; may be nil.</param>
      /// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
      constructor CreateHint(AOwner: TComponent; pPPI: Integer = 0);
      /// <summary>Sets the text and gives the window the size its font needs.</summary>
      /// <param name="ASigLabel">The signature, one line.</param>
      procedure SetSignature(const ASigLabel: string);      /// <param name="X"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="Y"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ASigLabel"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AActiveParam"><!-- drag-lint:auto type -->Integer</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.SignatureForm.ShowDragLintSignature (DragLint.Plugin.SignatureForm.pas)</para>
      /// <para>Calls: IntToStr, SystemParametersInfo</para>
      /// <para>Reads: FLabel, FCloseTimer</para>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Deactivate"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.DoClose"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.FormKeyDown"/>
      /// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.HandleTimerTick"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ShowSignature(X, Y: Integer; const ASigLabel: string; AActiveParam: Integer);
  end;

/// <summary><!-- drag-lint:auto sum -->---- public factory ----</summary>
/// <param name="ASigLabel"><!-- drag-lint:auto type -->const string</param>
/// <param name="AActiveParam"><!-- drag-lint:auto type -->Integer</param>
/// <param name="AScreenX"><!-- drag-lint:auto type -->Integer</param>
/// <param name="AScreenY"><!-- drag-lint:auto type -->Integer</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeSignatureHelp (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create, DragLint.Plugin.SignatureForm.TDragLintSignatureForm.ShowSignature</para>
/// <para>UI thread only -- touches Form, Application</para>
/// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.Create"/>
/// <seealso cref="DragLint.Plugin.SignatureForm.TDragLintSignatureForm.ShowSignature"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowDragLintSignature(const ASigLabel: string; AActiveParam: Integer; AScreenX, AScreenY: Integer);

implementation

uses
  System.Math,
  System.Types,
  DragLint.Plugin.ThemeHook;

{ ---- TDragLintSignatureForm ---- }

constructor TDragLintSignatureForm.CreateHint(AOwner: TComponent; pPPI: Integer);
begin
  inherited CreateScaledNew(AOwner, pPPI);

  Caption    := '';
  BorderStyle:= bsNone;
  FormStyle  := fsStayOnTop;
  Color      := ThemeColor(clInfoBk);
  KeyPreview := True;
  Position   := poDesigned;

  OnKeyDown:= FormKeyDown;

  FLabel:= TLabel.Create(Self);
  FLabel.Parent:= Self;
  FLabel.Align := alClient;
  FLabel.Layout:= tlCenter;
  if not ThemeCodeFont(FLabel.Font, CurrentPPI) then { a signature is code: the IDE editor font }
  begin
    FLabel.Font.Name:= 'Consolas';  // theme-ok: fallback outside the IDE or with no editor font -- REVIEWED 2026-12-23 IDETHEME25
    FLabel.Font.Size:= 9;  // theme-ok: size of the fallback / icon font above -- REVIEWED 2026-12-23 IDETHEME25
  end;
  FLabel.Color   := Color;
  FLabel.AutoSize:= False;

  FCloseTimer:= TTimer.Create(Self);
  FCloseTimer.Enabled := False;
  FCloseTimer.Interval:= 30000;
  FCloseTimer.OnTimer := HandleTimerTick;
  ThemeForm(Self, TDragLintSignatureForm);
  { after ThemeForm: a tooltip keeps the info colours, mapped through the IDE theme }
  Color            := ThemeColor(clInfoBk);
  FLabel.Color     := Color;
  FLabel.Font.Color:= ThemeColor(clInfoText);
end; // constructor

procedure TDragLintSignatureForm.DoClose(var Action: TCloseAction);
begin
  inherited;
  Action:= caFree;
end;

procedure TDragLintSignatureForm.Deactivate;
begin
  inherited;
  Close;
end;

procedure TDragLintSignatureForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key:= 0;
    Close;
  end;
end;

procedure TDragLintSignatureForm.HandleTimerTick(Sender: TObject);
begin
  FCloseTimer.Enabled:= False;
  Close;
end;

procedure TDragLintSignatureForm.SetSignature(const ASigLabel: string);
const
  { pixels at 96 dpi }
  MIN_WIDTH  = 300;
  MIN_HEIGHT = 32;
  PAD_WIDTH  = 16;
  PAD_HEIGHT = 8;
begin
  FLabel.Caption:= '  ' + ASigLabel + '  ';
  Canvas.Font:= FLabel.Font;
  var TextSize: TSize:= Canvas.TextExtent(FLabel.Caption);
  ClientWidth := Max(ScaleValue(MIN_WIDTH), TextSize.cx + ScaleValue(PAD_WIDTH));
  ClientHeight:= Max(ScaleValue(MIN_HEIGHT), TextSize.cy + ScaleValue(PAD_HEIGHT));
end;

procedure TDragLintSignatureForm.ShowSignature(X, Y: Integer; const ASigLabel: string; AActiveParam: Integer);
var
  MonR: TRect;
begin
  { Show full signature; active-parameter indicator in the caption }
  if AActiveParam >= 0 then Caption:= 'arg ' + IntToStr(AActiveParam + 1)
  else Caption:= '';

  SetSignature(ASigLabel);

  Left:= X;
  Top := Y;
  { Clamp to work area }
  if SystemParametersInfo(SPI_GETWORKAREA, 0, @MonR, 0) then
  begin
    Left:= Max(MonR.Left, Min(X, MonR.Right - Width));
    Top := Max(MonR.Top, Min(Y, MonR.Bottom - Height));
  end;

  FCloseTimer.Enabled:= True;
  Show;
end; // procedure

{ ---- public factory ---- }

procedure ShowDragLintSignature(const ASigLabel: string; AActiveParam: Integer; AScreenX, AScreenY: Integer);
var
  Form: TDragLintSignatureForm;
begin
  Form:= TDragLintSignatureForm.CreateHint(Application);
  Form.ShowSignature(AScreenX, AScreenY, ASigLabel, AActiveParam);
end;

end.
