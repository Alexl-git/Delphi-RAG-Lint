unit DragLint.Plugin.CompletionForm;

{ Borderless completion popup for drag-lint LSP completion results.
  Auto-closes on ESC key, deactivation (click outside).
  Call ShowDragLintCompletion() from the main thread only. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.JSON
  , Vcl.Forms
  , Vcl.Controls
  , Vcl.StdCtrls
  , Vcl.Graphics
  , Winapi.Windows
  , Winapi.Messages
  , ToolsAPI.Editor               { INTACodeEditorOptions -- the theme handle }
  ;

type
  /// <param name="AInsertText"><!-- drag-lint:auto type -->const string</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.CompletionForm.pas), DragLint.Plugin.CompletionForm.ShowDragLintCompletion (DragLint.Plugin.CompletionForm.pas), DragLint.Plugin.CompletionForm.TDragLintCompletionForm.ShowAt (DragLint.Plugin.CompletionForm.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCompletionInsertCallback = reference to procedure(const AInsertText: string);

  /// <summary>One completion row, kept as PARTS rather than a flat string so
  /// each part can be drawn in its own colour.</summary>
  /// <remarks>
  /// The old code concatenated glyph + label + detail into a single
  /// listbox string, which is why the popup could not be themed: by draw time
  /// there was nothing left to tell a type from a name.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.CompletionForm.pas), DragLint.Plugin.CompletionForm.TDragLintCompletionForm.ListBoxDrawItem (DragLint.Plugin.CompletionForm.pas)</para>
  /// <para>Used in units: DragLint.Plugin.CompletionForm</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLCompletionRow = record
    KindWord : string;   { 'procedure', 'function', 'property', ... }
    Name     : string;
    Params   : string;   { '(const S: string)' -- empty when the symbol takes none }
    ReturnTyp: string;   { 'Integer' -- empty for procedures and non-routines }
    Quals    : string;   { '[protected]', '[read-only]' -- already bracketed }
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.CompletionForm.ShowDragLintCompletion (DragLint.Plugin.CompletionForm.pas), DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList (DragLint.Plugin.CompletionForm.pas)</para>
  /// <para>Used in units: DragLint.Plugin.CompletionForm</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintCompletionForm = class(TForm)
    private
      FListBox    : TListBox                 ;
      FInsertTexts: TArray<string>           ;
      FRows       : TArray<TDLCompletionRow> ;
      FSynOpts    : INTACodeEditorOptions    ;
      FOnInsert   : TCompletionInsertCallback;
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <param name="Key"><!-- drag-lint:auto type -->var Word</param>
      /// <param name="Shift"><!-- drag-lint:auto type -->TShiftState</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList (DragLint.Plugin.CompletionForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoInsertSelected</para>
      /// <para>Reads: FListBox</para>
      /// <para>Mutates: Key (var)</para>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoInsertSelected"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.Deactivate"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoClose"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FillList"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList (DragLint.Plugin.CompletionForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoInsertSelected</para>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoInsertSelected"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.Deactivate"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoClose"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FillList"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ListBoxDblClick(Sender: TObject);
      /// <param name="AControl"><!-- drag-lint:auto type -->TWinControl</param>
      /// <param name="AIndex"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ARect"><!-- drag-lint:auto type -->TRect</param>
      /// <param name="AState"><!-- drag-lint:auto type -->TOwnerDrawState</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList (DragLint.Plugin.CompletionForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.ListBoxDrawItem.Run, DragLint.Plugin.CompletionText.CompletionTypeSeparator, DragLint.Plugin.Theme.ThemedColor, EnsureReadable, ScaleValue, SyntaxColorFor</para>
      /// <para>Reads: FRows</para>
      /// <para>UI thread only -- touches AControl</para>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.ListBoxDrawItem.Run"/>
      /// <seealso cref="DragLint.Plugin.CompletionText.CompletionTypeSeparator"/>
      /// <seealso cref="DragLint.Plugin.Theme.ThemedColor"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.Deactivate"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ListBoxDrawItem(AControl: TWinControl; AIndex: Integer;
                                ARect: TRect; AState: TOwnerDrawState);
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FormKeyDown (DragLint.Plugin.CompletionForm.pas), DragLint.Plugin.CompletionForm.TDragLintCompletionForm.ListBoxDblClick (DragLint.Plugin.CompletionForm.pas)</para>
      /// <para>Calls: FOnInsert</para>
      /// <para>Reads: FListBox, FInsertTexts, FOnInsert</para>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.Deactivate"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoClose"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FillList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FormKeyDown"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoInsertSelected;
    protected
      /// <param name="Action"><!-- drag-lint:auto type -->var TCloseAction</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Mutates: Action (var)</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.Deactivate"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoInsertSelected"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FillList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FormKeyDown"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoClose(var Action: TCloseAction); override;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoClose"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.DoInsertSelected"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FillList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FormKeyDown"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Deactivate; override;
    public
      /// <summary><!-- drag-lint:auto sum -->---- TDragLintCompletionForm ----</summary>
      /// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
      /// <param name="pPPI">Screen resolution the form is laid out for; 0 = that of the screen.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.CompletionForm.ShowDragLintCompletion (DragLint.Plugin.CompletionForm.pas)</para>
      /// <para>Calls: CreateScaledNew, DragLint.Plugin.Theme.OnIdeThemeChanged, DragLint.Plugin.Theme.ThemedColor, DragLint.Plugin.ThemeHook.ThemeForm, DragLint.Plugin.WindowFit.LineHeight, DragLint.Plugin.WindowFit.SetCodeFont, ScaleValue</para>
      /// <para>constructor</para>
      /// <para>Reads: FListBox   Writes: FListBox</para>
      /// <seealso cref="DragLint.Plugin.Theme.OnIdeThemeChanged"/>
      /// <seealso cref="DragLint.Plugin.Theme.ThemedColor"/>
      /// <seealso cref="DragLint.Plugin.ThemeHook.ThemeForm"/>
      /// <seealso cref="DragLint.Plugin.WindowFit.LineHeight"/>
      /// <seealso cref="DragLint.Plugin.WindowFit.SetCodeFont"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor CreateList(AOwner: TComponent; pPPI: Integer = 0);
      /// <param name="X"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="Y"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AItems"><!-- drag-lint:auto type -->TJSONArray</param>
      /// <param name="AOnInsert"><!-- drag-lint:auto type -->const TCompletionInsertCallback</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.CompletionForm.ShowDragLintCompletion (DragLint.Plugin.CompletionForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FillList, DragLint.Plugin.WindowFit.PopupBounds, DragLint.Plugin.WindowFit.WorkAreaAt, Point</para>
      /// <para>Writes: FOnInsert</para>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.FillList"/>
      /// <seealso cref="DragLint.Plugin.WindowFit.PopupBounds"/>
      /// <seealso cref="DragLint.Plugin.WindowFit.WorkAreaAt"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList"/>
      /// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.Deactivate"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ShowAt(X, Y: Integer; AItems: TJSONArray; const AOnInsert: TCompletionInsertCallback);
      /// <summary>Fills the list and gives the window the size its rows need, without showing it.</summary>
      /// <param name="AItems">The LSP completion items; may be nil.</param>
      /// <remarks>ShowAt calls it; public for the layout tests.</remarks>
      procedure FillList(AItems: TJSONArray);
  end;

/// <summary><!-- drag-lint:auto sum -->---- public factory ----</summary>
/// <param name="AItems"><!-- drag-lint:auto type -->TJSONArray</param>
/// <param name="AScreenX"><!-- drag-lint:auto type -->Integer</param>
/// <param name="AScreenY"><!-- drag-lint:auto type -->Integer</param>
/// <param name="AOnInsert"><!-- drag-lint:auto type -->const TCompletionInsertCallback</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.DoCompletion (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList, DragLint.Plugin.CompletionForm.TDragLintCompletionForm.ShowAt, DragLint.Plugin.WindowFit.PPIAt, Point</para>
/// <para>UI thread only -- touches Form, Application</para>
/// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList"/>
/// <seealso cref="DragLint.Plugin.CompletionForm.TDragLintCompletionForm.ShowAt"/>
/// <seealso cref="DragLint.Plugin.WindowFit.PPIAt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowDragLintCompletion(AItems: TJSONArray; AScreenX, AScreenY: Integer; const AOnInsert: TCompletionInsertCallback);

implementation

uses
  DRagLint.Hover.Contrast { EnsureReadable -- keep every run legible }
  , DragLint.Plugin.CompletionText { kind word + signature split, pure and guarded }
  , DragLint.Plugin.Theme { ThemedColor -- the IDE's theme, not Windows' }
  , DragLint.Plugin.SyntaxColors { the SAME palette the hover popup renders in }
  , System.Math
  , DragLint.Plugin.ThemeHook
  , DragLint.Plugin.WindowFit
  ;

const
  { padding, in pixels before DPI scaling, added to the text height of one completion row }
  ROW_PADDING = 6;
  { left edge of the text and room above it in a row, before DPI scaling }
  ROW_INDENT  = 4;
  ROW_TOP     = 1;

{ ---- text helpers ----
  KindWord and SplitSignature MOVED to DragLint.Plugin.CompletionText, which is
  pure and therefore testable from a console harness; this unit is not. Local
  aliases keep the call sites below reading the same. }

function KindWord(AKind: Integer): string;
begin
  Result:= CompletionKindWord(AKind);
end;

procedure SplitSignature(const ASignature: string; out AParams, AReturn: string);
begin
  SplitCompletionSignature(ASignature, AParams, AReturn);
end;

{ ---- TDragLintCompletionForm ---- }

constructor TDragLintCompletionForm.CreateList(AOwner: TComponent; pPPI: Integer);
begin
  inherited CreateScaledNew(AOwner, pPPI);

  Caption    := '';
  BorderStyle:= bsNone;
  FormStyle  := fsStayOnTop;
  { The IDE themes itself through IOTAIDEThemingServices, NOT the process-global
    VCL TStyleManager -- so a bare clWindow is the WINDOWS system colour and
    stays white while the IDE is visibly dark. Reported 2026-08-19: "the
    completion popup is light while the IDE is dark". DragLint.Plugin.Theme is
    where that was already worked out for the hover popup; going through it
    rather than re-deriving an answer here is the point of it being shared. }
  Color      := ThemedColor(clWindow);
  KeyPreview := True;
  Position   := poDesigned;

  OnKeyDown:= FormKeyDown;

  FListBox:= TListBox.Create(Self);
  FListBox.Parent     := Self;
  FListBox.Align      := alClient;
  FListBox.BorderStyle:= bsNone;
  FListBox.Color      := ThemedColor(clWindow);
  SetCodeFont(FListBox.Font, PixelsPerInch); { completion rows are code: the IDE editor font }
  FListBox.TabStop   := False;
  FListBox.OnDblClick:= ListBoxDblClick;
  { Owner-drawn so each part of a row can carry its own colour. lbOwnerDrawFixed
    (not Variable) because every row is one line of the same height -- the
    listbox never has to ask for a per-item height. }
  FListBox.Style      := lbOwnerDrawFixed;
  FListBox.ItemHeight := LineHeight(FListBox.Font) + ScaleValue(ROW_PADDING); { follows the editor font, not a fixed 18 px }
  FListBox.OnDrawItem := ListBoxDrawItem;
  ThemeForm(Self, TDragLintCompletionForm); { IDETHEME25: style hooks + live theme switch }
  Color         := ThemedColor(clWindow);
  FListBox.Color:= Color;
  OnIdeThemeChanged(Self, procedure
    begin
      Color         := ThemedColor(clWindow);
      FListBox.Color:= Color;
    end);
end; // constructor

procedure TDragLintCompletionForm.ListBoxDrawItem(AControl: TWinControl; AIndex: Integer;
  ARect: TRect; AState: TOwnerDrawState);
{ Draws one row as coloured runs: kind, name, parameters, return type.

  Every colour goes through EnsureReadable against the row's ACTUAL background
  before it is drawn, so the selected row (system highlight, often dark) does
  not swallow a dark-blue keyword -- the same guard the hover popup applies. }
var
  Cnv : TCanvas;
  Row : TDLCompletionRow;
  X   : Integer;
  Bg  : TColor ;

  procedure Run(const AText: string; ARole: TDLSynRole; ABold: Boolean = False);
  begin
    if AText = '' then Exit;
    Cnv.Font.Color:= EnsureReadable(SyntaxColorFor(FSynOpts, ARole), Bg);
    if ABold then Cnv.Font.Style:= [fsBold] else Cnv.Font.Style:= [];
    Cnv.TextOut(X, ARect.Top + ScaleValue(ROW_TOP), AText);
    Inc(X, Cnv.TextWidth(AText));
  end;

begin
  if (AControl is not TListBox) then Exit;
  Cnv:= (AControl as TListBox).Canvas;

  { Both through the IDE's theme. Bg is also what every run's contrast is
    measured against, so getting it wrong does not merely paint the wrong
    background -- it makes EnsureReadable correct each foreground against a
    colour that is not on screen. }
  if odSelected in AState then Bg:= ThemedColor(clHighlight) else Bg:= ThemedColor(clWindow);
  Cnv.Brush.Color:= Bg;
  Cnv.FillRect(ARect);

  if (AIndex < 0) or (AIndex > High(FRows)) then Exit;
  Row:= FRows[AIndex];

  X:= ARect.Left + ScaleValue(ROW_INDENT);
  Cnv.Brush.Style:= bsClear;
  try
    { kind first -- it classifies the row and must not out-shout the name. Gold
      (srKind) rather than srKeyword: in reserved-word blue it read as part of
      the signature rather than a label on it. }
    if Row.KindWord <> '' then
    begin
      Run(Row.KindWord, srKind);
      Run(' ', srMuted);
    end;
    Run(Row.Name, srName, True);
    Run(Row.Params, srParam);
    if Row.ReturnTyp <> '' then
    begin
      Run(CompletionTypeSeparator(Row.ReturnTyp), srOperator);
      Run(Row.ReturnTyp, srType);
    end;
    if Row.Quals <> '' then
    begin
      Run(' ', srMuted);
      Run(Row.Quals, srMuted);
    end;
  finally
    Cnv.Brush.Style:= bsSolid;
    Cnv.Font.Style := [];
  end;
end; // procedure

procedure TDragLintCompletionForm.DoClose(var Action: TCloseAction);
begin
  inherited;
  Action:= caFree;
end;

procedure TDragLintCompletionForm.Deactivate;
begin
  inherited;
  Close;
end;

procedure TDragLintCompletionForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE:
    begin
      Key:= 0;
      Close;
    end;
    VK_RETURN:
    begin
      Key:= 0;
      DoInsertSelected;
    end;
    VK_UP, VK_DOWN:
    begin
      { let the ListBox handle arrow keys }
      FListBox.SetFocus;
    end;
  end; // case
end; // procedure

procedure TDragLintCompletionForm.ListBoxDblClick(Sender: TObject);
begin
  DoInsertSelected;
end;

procedure TDragLintCompletionForm.DoInsertSelected;
var
  Idx: Integer;
begin
  Idx:= FListBox.ItemIndex;
  if (Idx >= 0) and (Idx <= High(FInsertTexts)) then
  begin
    if Assigned(FOnInsert) then FOnInsert(FInsertTexts[Idx]);
    Close;
  end;
end;

procedure TDragLintCompletionForm.FillList(AItems: TJSONArray);
const
  MAX_DETAIL = 60;
  { pixels at 96 dpi; PAD_W holds the scroll bar }
  MAX_H      = 320;
  PAD_H      = 12;
  PAD_W      = 40;
  MIN_W      = 250;
var
  i         : Integer    ;
  ItemObj   : TJSONObject;
  LabelStr  : string     ;
  DetailStr : string     ;
  InsertStr : string     ;
  KindInt   : Integer    ;
  DisplayStr: string     ;
  Count     : Integer    ;
begin
  FListBox.Items.BeginUpdate;
  try
    FListBox.Items.Clear;
    Count:= 0;
    if AItems <> nil then Count:= AItems.Count;
    SetLength(FInsertTexts, Count);
    SetLength(FRows       , Count);
    { Resolve the IDE colour interface ONCE per show, not per row and never per
      run -- the draw handler is called for every visible row on every repaint. }
    FSynOpts:= AcquireEditorColors;

    for i:= 0 to Count - 1 do
    begin
      LabelStr := '';
      DetailStr:= '';
      InsertStr:= '';
      KindInt  := 0;

      if AItems[i] is TJSONObject then
      begin
        ItemObj:= AItems[i] as TJSONObject;
        ItemObj.TryGetValue<string>('label'     , LabelStr );
        ItemObj.TryGetValue<string>('detail'    , DetailStr);
        ItemObj.TryGetValue<string>('insertText', InsertStr);
        ItemObj.TryGetValue<Integer>('kind', KindInt);
      end;

      if InsertStr = '' then InsertStr:= LabelStr;
      FInsertTexts[i]:= InsertStr;

      { The engine prefixes qualifiers that decide USABILITY -- '[protected]',
        '[read-only]' -- onto detail. Peel them off so they can be drawn muted
        instead of being mistaken for part of the signature. }
      FRows[i].Quals:= '';
      DetailStr:= Trim(DetailStr);
      if (DetailStr <> '') and (DetailStr[Low(string)] = '[') then
      begin
        var RB: Integer:= Pos(']', DetailStr);
        if RB > 0 then
        begin
          FRows[i].Quals:= Copy(DetailStr, Low(string), RB);
          DetailStr:= Trim(Copy(DetailStr, RB + 1, MaxInt));
        end;
      end;

      { The engine no longer sends a qualified name here -- MakeCompletionItem
        used to fall back to one when a symbol had no signature, and it is now
        simply empty. The scrub that lived here matched
        `Pos('.' + LabelStr, DetailStr) > 0`, which ALSO blanked a genuine
        signature containing '.' + the member's name (a parameter typed
        `TRec.Value` on a member called `Value`) -- so it is deleted rather than
        kept as belt-and-braces. Guarded engine-side by
        DLTester DLT.T4fs1.CompletionDetailTypeGuard.

        Only `detail = label` is still worth defending against, because it costs
        nothing and an empty type slot is the correct rendering either way. }
      if SameText(DetailStr, LabelStr) then DetailStr:= '';

      FRows[i].KindWord:= KindWord(KindInt);
      FRows[i].Name    := LabelStr;
      SplitSignature(DetailStr, FRows[i].Params, FRows[i].ReturnTyp);

      if Length(FRows[i].Params) > MAX_DETAIL then
        FRows[i].Params:= Copy(FRows[i].Params, Low(string), MAX_DETAIL) + '...)';

      DisplayStr:= FRows[i].KindWord + ' ' + FRows[i].Name + FRows[i].Params;
      { The separator is asked for rather than fixed at ': ' because a const
        whose type could not be inferred carries only its VALUE ('= A * 2'),
        and a colon in front of that reads as `const Derived: = A * 2`. }
      if FRows[i].ReturnTyp <> '' then
        DisplayStr:= DisplayStr + CompletionTypeSeparator(FRows[i].ReturnTyp) + FRows[i].ReturnTyp;
      if FRows[i].Quals     <> '' then DisplayStr:= DisplayStr + ' ' + FRows[i].Quals;

      { The listbox still needs an item per row (owner-draw paints over it, but
        the count and selection come from Items). }
      FListBox.Items.Add(DisplayStr);
    end; // for
  finally
    FListBox.Items.EndUpdate;
  end; // try

  if FListBox.Items.Count > 0 then FListBox.ItemIndex:= 0;

  { the name of a row is bold, so the whole row is measured bold: never too narrow }
  Width := Max(ScaleValue(MIN_W), WidestText(FListBox.Font, FListBox.Items.ToStringArray, [fsBold]) + ScaleValue(PAD_W));
  Height:= Min(Max(1, Count) * FListBox.ItemHeight + ScaleValue(PAD_H), ScaleValue(MAX_H));
end; // procedure

procedure TDragLintCompletionForm.ShowAt(X, Y: Integer; AItems: TJSONArray; const AOnInsert: TCompletionInsertCallback);
begin
  FOnInsert:= AOnInsert;
  FillList(AItems);
  BoundsRect:= PopupBounds(Point(X, Y), Width, Height, WorkAreaAt(Point(X, Y)));
  Show;
end;
{ ---- public factory ---- }

procedure ShowDragLintCompletion(AItems: TJSONArray; AScreenX, AScreenY: Integer; const AOnInsert: TCompletionInsertCallback);
var
  Form: TDragLintCompletionForm;
begin
  Form:= TDragLintCompletionForm.CreateList(Application, PPIAt(Point(AScreenX, AScreenY)));
  Form.ShowAt(AScreenX, AScreenY, AItems, AOnInsert);
end;

end.
