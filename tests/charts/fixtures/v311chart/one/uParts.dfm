object frmParts: TfrmParts
  Left = 0
  Top = 0
  Caption = 'Parts'
  ClientHeight = 120
  ClientWidth = 360
  OnCreate = FormCreate
  TextHeight = 13
  object edtPart: TDBEdit
    Left = 80
    Top = 16
    Width = 250
    Height = 21
    DataField = 'PART_NAME'
    DataSource = dsParts
    TabOrder = 0
  end
  object dsParts: TDataSource
    Left = 40
    Top = 64
  end
end
