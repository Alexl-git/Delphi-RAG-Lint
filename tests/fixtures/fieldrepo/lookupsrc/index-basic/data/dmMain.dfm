object dmMain: TdmMain
  Height = 200
  Width = 300
  object qryUnits: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM UNITS')
    Left = 8
    Top = 8
  end
  object qryCust: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM CUSTOMER')
    Left = 8
    Top = 56
  end
  object qryCodes: TFDQuery
    BeforeOpen = qryCodesBeforeOpen
    SQL.Strings = (
      'SELECT ID, NAME FROM CODES')
    Left = 8
    Top = 104
  end
end