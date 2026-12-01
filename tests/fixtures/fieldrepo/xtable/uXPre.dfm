object frmXPre: TfrmXPre
  Left = 0
  Top = 0
  Caption = 'XPre'
  object qryPre: TFDQuery
    OnCalcFields = qryPreCalcFields
    SQL.Strings = (
      'SELECT C.CHID, C.RVAL, M.DECIMALS'
      'FROM IPCHART C'
      'JOIN INSPRSLT I ON I.INSPID = C.INSPID'
      'LEFT JOIN MSCLIST M ON (M.MSCID = I.MSCID)')
    object qryPreCHID: TIntegerField
      FieldName = 'CHID'
    end
    object qryPreRVAL: TFloatField
      FieldName = 'RVAL'
    end
    object qryPreDECIMALS: TIntegerField
      FieldName = 'DECIMALS'
    end
    object qryPreLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL: TStringField
      FieldKind = fkCalculated
      FieldName = 'LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL'
      Size = 40
      Calculated = True
    end
  end
end
