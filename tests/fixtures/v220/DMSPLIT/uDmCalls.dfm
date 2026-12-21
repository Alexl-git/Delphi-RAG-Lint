object DmCalls: TDmCalls
  Height = 200
  Width = 300
  object conC: TFDConnection
    Left = 16
    Top = 16
  end
  object qryP: TFDQuery
    Connection = conC
    SQL.Strings = (
      'select * from P')
    Left = 96
    Top = 16
  end
  object qryQ: TFDQuery
    Connection = conC
    SQL.Strings = (
      'select * from Q')
    Left = 176
    Top = 16
  end
end
