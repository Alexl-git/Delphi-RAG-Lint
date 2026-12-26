unit DragLint.Plugin.TreeSelection;
{ IDECLOSE29. A tree view draws its selected row in an "inactive" grey while another window has the focus, and the panel's
  trees never have it while the user types: #333333 on #2D2F32 in the dark IDE theme. The control ignores the background a
  custom draw handler sets for a selected row, so this draws the text of that row again, in the highlight colours of the
  theme, once the control is done with it. }

interface

uses
  Vcl.ComCtrls
  ;

/// <summary>Draws the selected rows of a tree in the theme's highlight colours, with and without the focus.</summary>
/// <param name="pTree">The tree. Its OnAdvancedCustomDrawItem is taken over; a handler that is set already keeps being called,
/// and a row it draws itself is left alone.</param>
/// <remarks>Main thread only. The colours are read at each paint, so a theme change needs no call. The helper belongs to the
/// tree and goes away with it.</remarks>
procedure ShowSelectionInThemeColors(pTree: TTreeView);

/// <summary>Scrolls a tree back to its left edge.</summary>
/// <param name="pTree">The tree; ignored while it has no window.</param>
/// <remarks>Making a long row visible also scrolls sideways, which moves the severity icons out of view.</remarks>
procedure ScrollTreeToLeft(pTree: TTreeView);

implementation

uses
  System.Classes
  , System.Types
  , Winapi.Messages
  , Winapi.Windows
  , Vcl.Graphics
  , DragLint.Plugin.ThemeHook
  ;

const
  TEXT_LEFT = 2; { where the control starts the text inside the rectangle of a row }

type
  TSelectionPainter = class(TComponent)
  private
    FBefore   : TTVAdvancedCustomDrawItemEvent; { the handler the tree had }
    FSelfDrawn: Boolean;                        { it drew the current row itself }
  public
    procedure DrawItem(pTree: TCustomTreeView; pNode: TTreeNode; pState: TCustomDrawState; pStage: TCustomDrawStage;
      var pPaintImages, pDefaultDraw: Boolean);
  end;

procedure TSelectionPainter.DrawItem(pTree: TCustomTreeView; pNode: TTreeNode; pState: TCustomDrawState; pStage: TCustomDrawStage;
  var pPaintImages, pDefaultDraw: Boolean);
begin
  if Assigned(FBefore) then FBefore(pTree, pNode, pState, pStage, pPaintImages, pDefaultDraw);
  if pStage = cdPrePaint then FSelfDrawn:= not pDefaultDraw;
  if (pStage <> cdPostPaint) or FSelfDrawn or (cdsSelected not in pState) then Exit;
  pTree.Canvas.Brush.Color:= ColorToRGB(ThemeColor(clHighlight));
  pTree.Canvas.Font.Color := ColorToRGB(ThemeColor(clHighlightText));
  var Row: TRect:= pNode.DisplayRect({TextOnly=}True);
  pTree.Canvas.FillRect(Row);
  Row.Left:= Row.Left + TEXT_LEFT;
  var Caption: string:= pNode.Text;
  pTree.Canvas.TextRect(Row, Caption, [tfLeft, tfVerticalCenter, tfSingleLine, tfNoPrefix, tfNoClip]);
end;

procedure ShowSelectionInThemeColors(pTree: TTreeView);
begin
  var Painter: TSelectionPainter:= TSelectionPainter.Create(pTree);
  Painter.FBefore:= pTree.OnAdvancedCustomDrawItem;
  pTree.OnAdvancedCustomDrawItem:= Painter.DrawItem;
end;

procedure ScrollTreeToLeft(pTree: TTreeView);
begin
  if pTree.HandleAllocated then SendMessage(pTree.Handle, WM_HSCROLL, SB_LEFT, 0);
end;

end.