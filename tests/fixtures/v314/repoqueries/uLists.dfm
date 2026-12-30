object dmLists: TdmLists
  Height = 200
  Width = 300
  object qryBad: TFDQuery
    SQL.Strings = (
      'SELECT O.ID, C.NAME'
      'FROM ORDERS O'
      'JOIN CUSTOMERS C ON C.NAME = O.NOTE'
      'WHERE C.CITY = :CITY')
  end
  object qryGood: TFDQuery
    SQL.Strings = (
      'SELECT O.ID, C.NAME'
      'FROM ORDERS O'
      'JOIN CUSTOMERS C ON C.ID = O.CUSTOMER_ID'
      'WHERE O.ID = :ID')
  end
  object qryPart: TFDQuery
    SQL.Strings = (
      'SELECT T.RESULT'
      'FROM LINE_TESTS T, ORDER_LINES L'
      'WHERE T.LINE_NO = L.LINE_NO AND T.ID = :ID')
  end
end