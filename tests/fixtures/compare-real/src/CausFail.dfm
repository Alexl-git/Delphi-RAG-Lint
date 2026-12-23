object frmCausFail: TfrmCausFail
  Caption = 'Failure causes'
  object qryCausFail: TFDQuery
    SQL.Strings = (
      'SELECT ID, REASON FROM CAUSFAIL')
  end
  object tvCausFail: TcxGridDBTableView
    object colREASON: TcxGridDBColumn
      DataBinding.FieldName = 'REASON'
    end
  end
end
