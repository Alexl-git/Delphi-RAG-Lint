object dmData: TdmData
  Height = 240
  Width = 320
  object conData: TFDConnection
    Left = 24
    Top = 16
  end
  object qryShared: TFDQuery
    Connection = conData
    Left = 24
    Top = 64
  end
  object qryLonely: TFDQuery
    Connection = conData
    Left = 24
    Top = 112
  end
end
