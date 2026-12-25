object frmFields: TfrmFields
  Left = 200
  Top = 108
  Width = 400
  Height = 300
  OnResize = FormResize
  object pnlSide: TPanel
    Align = alLeft
    OnResize = pnlSideResize
  end
  object pnlPlain: TPanel
    Left = 100
  end
  object edtCount: TOvcSimpleField
    OnChange = edtCountChange
  end
  object spnCount: TSpinEdit
    Value = 1
  end
  object qryItems: TQuery
    AfterPost = qryItemsAfterPost
    BeforeCancel = qryItemsBeforeCancel
    BeforePost = qryItemsBeforePost
    OnCalcFields = CalcItems
    object qryItemsAmount: TFloatField
      FieldName = 'Amount'
      OnChange = qryItemsAmountChange
      OnValidate = qryItemsAmountValidate
    end
    object qryItemsNote: TStringField
      FieldName = 'Note'
      OnChange = qryItemsNoteChange
      OnGetText = qryItemsNoteGetText
      OnSetText = qryItemsNoteSetText
    end
    object qryItemsPlain: TFloatField
      FieldName = 'Plain'
    end
  end
  object qryDone: TFDQuery
    AfterExecute = qryDoneAfterExecute
  end
  object dsItems: TDataSource
    DataSet = qryItems
    OnDataChange = dsItemsDataChange
  end
end
