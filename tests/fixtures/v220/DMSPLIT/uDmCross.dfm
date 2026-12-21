object DmCross: TDmCross
  Height = 200
  Width = 300
  object conX: TFDConnection
    Left = 16
    Top = 16
  end
  object qryX: TFDQuery
    Connection = conX
    SQL.Strings = (
      'select * from X')
    Left = 96
    Top = 16
  end
  object qryY: TFDQuery
    Connection = conX
    SQL.Strings = (
      'select * from Y')
    Left = 176
    Top = 16
  end
end
