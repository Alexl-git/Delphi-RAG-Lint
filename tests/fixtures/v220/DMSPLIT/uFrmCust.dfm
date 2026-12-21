object FrmCust: TFrmCust
  Caption = 'Customers'
  OnShow = FormShow
  object grdCust: TDBGrid
    DataSource = DmFat.dsCust
  end
end
