object frmCust: TfrmCust
  Left = 0
  Top = 0
  Caption = 'Customers'
  ClientHeight = 300
  ClientWidth = 400
  OnShow = FormShow
  object grdCust: TDBGrid
    Left = 8
    Top = 8
    Width = 380
    Height = 280
    Hint = 'qryCust'
    DataSource = dsForm
  end
  object dsForm: TDataSource
    DataSet = dmMain.qryCust
    Left = 40
    Top = 40
  end
  object dsOrd: TDataSource
    DataSet = dmMain.qryOrders
    Left = 40
    Top = 96
  end
end
