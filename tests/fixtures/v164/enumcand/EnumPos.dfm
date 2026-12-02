object EnumPosForm: TEnumPosForm
  Left = 0
  Top = 0
  Caption = 'EnumPos'
  ClientHeight = 200
  ClientWidth = 300
  object rgStatus: TDBRadioGroup
    Left = 8
    Top = 8
    Width = 185
    Height = 105
    Caption = 'Status'
    DataField = 'STATUS'
    DataSource = DS
    Items.Strings = (
      'Active'
      'Retired'
      'Expired')
    Values.Strings = (
      'A'
      'R'
      'X')
    TabOrder = 0
  end
  object DS: TDataSource
    DataSet = Q
    Left = 200
    Top = 8
  end
  object Q: TFDQuery
    SQL.Strings = (
      'SELECT * FROM ORDERS')
    Left = 240
    Top = 8
    object QKIND: TSmallintField
      FieldName = 'KIND'
    end
  end
end