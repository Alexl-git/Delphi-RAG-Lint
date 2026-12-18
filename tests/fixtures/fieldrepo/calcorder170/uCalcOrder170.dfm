object frmCalcOrder170: TfrmCalcOrder170
  Left = 0
  Top = 0
  Caption = 'Calc order 1.70'
  ClientHeight = 200
  ClientWidth = 400
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 15
  object memOrders: TFDMemTable
    OnCalcFields = memOrdersCalcFields
    FieldDefs = <>
    UpdateOptions.UpdateTableName = 'ORDERS'
    Left = 40
    Top = 40
    object memOrdersQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memOrdersPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object memOrdersNET: TFloatField
      FieldKind = fkCalculated
      FieldName = 'NET'
      Calculated = True
    end
    object memOrdersTAX: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TAX'
      Calculated = True
    end
    object memOrdersTOTAL: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      Calculated = True
    end
    object memOrdersFLAG: TBooleanField
      FieldKind = fkCalculated
      FieldName = 'FLAG'
      Calculated = True
    end
  end
end