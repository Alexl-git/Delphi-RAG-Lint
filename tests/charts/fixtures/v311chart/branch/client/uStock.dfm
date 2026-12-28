object frmStock: TfrmStock
  Left = 0
  Top = 0
  Caption = 'Stock'
  ClientHeight = 200
  ClientWidth = 400
  OnCreate = FormCreate
  TextHeight = 15
  object edtPlain: TDBEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 23
    DataField = 'TITLE'
    DataSource = dsPlain
    TabOrder = 0
  end
  object edtCached: TDBEdit
    Left = 8
    Top = 40
    Width = 200
    Height = 23
    DataField = 'TITLE'
    DataSource = dsCached
    TabOrder = 0
  end
  object edtMore: TDBEdit
    Left = 8
    Top = 72
    Width = 200
    Height = 23
    DataField = 'TITLE'
    DataSource = dsMore
    TabOrder = 0
  end
  object mtPlain: TFDMemTable
    Left = 240
    Top = 104
  end
  object dsPlain: TDataSource
    DataSet = mtPlain
    Left = 300
    Top = 104
  end
  object mtCached: TFDMemTable
    Left = 240
    Top = 112
  end
  object dsCached: TDataSource
    DataSet = mtCached
    Left = 300
    Top = 112
  end
  object edtNamed: TDBEdit
    Left = 8
    Top = 104
    Width = 200
    Height = 23
    DataField = 'TITLE'
    DataSource = dsNamed
    TabOrder = 0
  end
  object mtNamed: TFDMemTable
    Left = 240
    Top = 128
  end
  object dsNamed: TDataSource
    DataSet = mtNamed
    Left = 300
    Top = 128
  end
  object mtMore: TFDMemTable
    Left = 240
    Top = 120
  end
  object dsMore: TDataSource
    DataSet = mtMore
    Left = 300
    Top = 120
  end
end