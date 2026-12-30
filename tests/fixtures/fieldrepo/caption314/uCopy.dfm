object frmCopy: TfrmCopy
  Left = 0
  Top = 0
  Caption = 'Copied labels'
  object tblC: TTable
    TableName = 'PARTS'
  end
  object dsC: TDataSource
    DataSet = tblC
  end
  object lblLOT: TcxLabel
    Left = 10
    Top = 10
    Caption = 'Company'
  end
  object edtLOT: TcxDBTextEdit
    Left = 120
    Top = 10
    DataBinding.DataField = 'LOT'
    DataBinding.DataSource = dsC
    Width = 100
  end
  object lblHOURS: TcxLabel
    Left = 10
    Top = 40
    Caption = 'Company'
  end
  object edtHOURS: TcxDBTextEdit
    Left = 120
    Top = 40
    DataBinding.DataField = 'HOURS'
    DataBinding.DataSource = dsC
    Width = 100
  end
  object lblMADE: TcxLabel
    Left = 10
    Top = 70
    Caption = 'Company'
  end
  object edtMADE: TcxDBTextEdit
    Left = 120
    Top = 70
    DataBinding.DataField = 'MADE'
    DataBinding.DataSource = dsC
    Width = 100
  end
  object lblPLACE: TcxLabel
    Left = 10
    Top = 100
    Caption = 'Place'
  end
  object edtPLACE: TcxDBTextEdit
    Left = 120
    Top = 100
    DataBinding.DataField = 'PLACE'
    DataBinding.DataSource = dsC
    Width = 100
  end
  object lblSHAPE: TcxLabel
    Left = 10
    Top = 130
    Caption = 'Place'
  end
  object edtSHAPE: TcxDBTextEdit
    Left = 120
    Top = 130
    DataBinding.DataField = 'SHAPE'
    DataBinding.DataSource = dsC
    Width = 100
  end
  object lblCOLOR: TcxLabel
    Left = 10
    Top = 160
    Caption = 'Paint ='
  end
  object edtCOLOR: TcxDBTextEdit
    Left = 120
    Top = 160
    DataBinding.DataField = 'COLOR'
    DataBinding.DataSource = dsC
    Width = 100
  end
  object lblWEIGHT: TcxLabel
    Left = 10
    Top = 190
    Caption = 'over'
  end
  object edtWEIGHT: TcxDBTextEdit
    Left = 120
    Top = 190
    DataBinding.DataField = 'WEIGHT'
    DataBinding.DataSource = dsC
    Width = 100
  end
  object lblQTY: TcxLabel
    Left = 10
    Top = 220
    Caption = 'Pcs.'
  end
  object edtQTY: TcxDBTextEdit
    Left = 120
    Top = 220
    DataBinding.DataField = 'QTY'
    DataBinding.DataSource = dsC
    Width = 100
  end
  object lblGRADE: TcxLabel
    Left = 10
    Top = 250
    Caption = 'quality grade'
  end
  object edtGRADE: TcxDBTextEdit
    Left = 120
    Top = 250
    DataBinding.DataField = 'GRADE'
    DataBinding.DataSource = dsC
    Width = 100
  end
end
