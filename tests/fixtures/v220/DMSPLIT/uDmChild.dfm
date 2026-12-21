inherited DmChild: TDmChild
  object qryChild: TFDQuery
    Connection = conB
    SQL.Strings = (
      'select * from CHILD')
    Left = 96
    Top = 16
  end
  object qryChild2: TFDQuery
    Connection = conB
    SQL.Strings = (
      'select * from CHILD2')
    Left = 176
    Top = 16
  end
end
