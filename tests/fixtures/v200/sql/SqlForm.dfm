object dmSqlForm: TdmSqlForm
  Height = 480
  Width = 640
  object qBad: TFDQuery
    SQL.Strings = (
      'select A from T'
      'where B = null'
      'and C like '#39'%x'#39)
    Left = 40
    Top = 40
  end
  object qGood: TFDQuery
    SQL.Strings = (
      'update T'
      'set A = null'
      'where B is not distinct from null')
    Left = 120
    Top = 40
  end
  object uBad: TFDUpdateSQL
    InsertSQL.Strings = (
      'insert into T'
      'values (:A, :B)')
    ModifySQL.Strings = (
      'update T set A = null where B = :B')
    Left = 200
    Top = 40
  end
end
