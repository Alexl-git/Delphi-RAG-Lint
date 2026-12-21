object DmForeign: TDmForeign
  Height = 200
  Width = 300
  object conF: TFDConnection
    Left = 16
    Top = 16
  end
  object qryA: TFDQuery
    Connection = conF
    SQL.Strings = (
      'select * from A')
    Left = 96
    Top = 16
  end
  object qryB: TFDQuery
    Connection = conF
    SQL.Strings = (
      'select * from B')
    Left = 176
    Top = 16
  end
end