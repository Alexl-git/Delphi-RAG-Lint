object dmOther: TdmOther
  Height = 200
  Width = 300
  object qryLink: TFDQuery
    Connection = dmMain.conn
    MasterSource = dmMain.dsCust
    SQL.Strings = (
      'SELECT * FROM CUST_NOTES')
    Left = 40
    Top = 16
  end
end
