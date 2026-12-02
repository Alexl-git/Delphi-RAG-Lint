object dmC: TdmC
  Height = 300
  Width = 400
  object qryTwins: TFDQuery
    Active = True
    SQL.Strings = (
      'SELECT ID, NAME FROM TWINS')
  end
end
