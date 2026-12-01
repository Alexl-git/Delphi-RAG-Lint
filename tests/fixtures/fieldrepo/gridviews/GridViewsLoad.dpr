program GridViewsLoad;

{ Loads the fixture form the way an application does and prints what Delphi made of its banded and layout views: per
  banded column the field, band, column, row and the other Position values, the bands, per layout item the field, its
  layout item and the group that holds it, and whether the form class publishes each. run_v160_FRWRITE.ps1 builds it
  before and after `repo write-grid` wrote the form (1.61 FR2-VIEWS-W). }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, Vcl.Forms, FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.VCLUI.Wait, cxGridCustomView, cxGridCustomTableView, cxGridTableView, cxGridBandedTableView,
  cxGridDBBandedTableView, cxGridCustomLayoutView, cxGridLayoutView, cxGridDBLayoutView, dxLayoutContainer,
  uGridPlace in 'uGridPlace.pas';

procedure PrintBanded(pForm: TfrmPlace);
var
  VI: Integer;
  VColumn: TcxGridDBBandedColumn;
begin
  Writeln('bvOrders|', pForm.bvOrders.ClassName, '|bands=', pForm.bvOrders.Bands.Count, '|items=', pForm.bvOrders.ItemCount);
  for VI := 0 to pForm.bvOrders.Bands.Count - 1 do
    Writeln('  band', VI, '|caption=', pForm.bvOrders.Bands[VI].Caption, '|width=', pForm.bvOrders.Bands[VI].Width,
      '|parent=', pForm.bvOrders.Bands[VI].Position.BandIndex);
  for VI := 0 to pForm.bvOrders.ItemCount - 1 do
  begin
    VColumn := TcxGridDBBandedColumn(pForm.bvOrders.Items[VI]);
    Writeln('  ', VColumn.Name, '|', VColumn.ClassName, '|', VColumn.DataBinding.FieldName, '|band=', VColumn.Position.BandIndex,
      '|col=', VColumn.Position.ColIndex, '|row=', VColumn.Position.RowIndex, '|lines=', VColumn.Position.LineCount,
      '|published=', (pForm.FieldAddress(VColumn.Name) <> nil) and (PPointer(pForm.FieldAddress(VColumn.Name))^ = Pointer(VColumn)));
    { 1.62 GRIDPROP: the DevExpress fact behind placing a band-less column -- a column streamed without a band has no
      Position.Band and is not shown }
    Writeln('  shown|', VColumn.Name, '|hasband=', VColumn.Position.Band <> nil, '|visible=', VColumn.Visible,
      '|visibleindex=', VColumn.VisibleIndex);
  end;
end;

procedure PrintLayout(pForm: TfrmPlace);
var
  VI: Integer;
  VItem: TcxGridDBLayoutViewItem;
  VParent: string;
begin
  Writeln('lvOrders|', pForm.lvOrders.ClassName, '|items=', pForm.lvOrders.ItemCount);
  for VI := 0 to pForm.lvOrders.ItemCount - 1 do
  begin
    VItem := TcxGridDBLayoutViewItem(pForm.lvOrders.Items[VI]);
    VParent := '';
    if (VItem.LayoutItem <> nil) and (VItem.LayoutItem.Parent <> nil) then
      VParent := TComponent(VItem.LayoutItem.Parent).Name;
    Writeln('  ', VItem.Name, '|', VItem.ClassName, '|', VItem.DataBinding.FieldName, '|layoutitem=',
      if VItem.LayoutItem = nil then '' else VItem.LayoutItem.Name, '|group=', VParent,
      '|published=', (pForm.FieldAddress(VItem.Name) <> nil) and (PPointer(pForm.FieldAddress(VItem.Name))^ = Pointer(VItem)));
  end;
end;

var
  GForm: TfrmPlace;
begin
  try
    GForm := TfrmPlace.Create(nil);
    try
      PrintBanded(GForm);
      PrintLayout(GForm);
      Writeln('LOADED');
    finally
      GForm.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('FAILED ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.