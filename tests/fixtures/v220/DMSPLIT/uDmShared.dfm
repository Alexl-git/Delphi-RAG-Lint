object DmShared: TDmShared
  Height = 200
  Width = 300
  object conS: TFDConnection
    Left = 16
    Top = 16
  end
  object qryA: TFDQuery
    AfterOpen = SharedAfterOpen
    Connection = conS
    SQL.Strings = (
      'select * from A')
    Left = 96
    Top = 16
  end
  object qryB: TFDQuery
    AfterOpen = SharedAfterOpen
    Connection = conS
    SQL.Strings = (
      'select * from B')
    Left = 176
    Top = 16
  end
end
