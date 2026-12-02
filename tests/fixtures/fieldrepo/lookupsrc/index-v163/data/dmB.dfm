object dmB: TdmB
  Height = 300
  Width = 400
  object qryItems: TFDQuery
    Active = True
    SQL.Strings = (
      'SELECT ID, NAME FROM ITEMS')
  end
end
