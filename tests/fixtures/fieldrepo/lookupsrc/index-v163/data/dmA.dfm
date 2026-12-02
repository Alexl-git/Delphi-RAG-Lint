object dmA: TdmA
  Height = 300
  Width = 400
  object qryUnits: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM UNITS')
  end
  object qryUnitW: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM UNITW')
  end
  object qryCust: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM CUSTOMER')
  end
  object qryCustF: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM CUSTF')
  end
  object qryCustW: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM CUSTW')
  end
  object qryOpenArg: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM OPENS')
  end
  object qryOpenNone: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM OPENZ')
  end
  object qryItems: TFDQuery
    Active = True
    SQL.Strings = (
      'SELECT ID, NAME FROM ITEMS')
  end
  object qryTwins: TFDQuery
    Active = True
    SQL.Strings = (
      'SELECT ID, NAME FROM TWINS')
  end
end
