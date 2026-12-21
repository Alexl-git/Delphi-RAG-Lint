object FrmReport: TFrmReport
  Caption = 'Report'
  OnShow = FormShow
  object dsRep: TDataSource
    DataSet = DmFat.qryCustOrders
  end
end
