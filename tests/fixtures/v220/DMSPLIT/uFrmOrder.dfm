object FrmOrder: TFrmOrder
  Caption = 'Orders'
  OnShow = FormShow
  object grdOrder: TDBGrid
    DataSource = DmFat.dsOrder
  end
end
