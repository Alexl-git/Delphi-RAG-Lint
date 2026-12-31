object frmPatients: TfrmPatients
  Caption = 'Patients'
  OnCreate = FormCreate
  object lbNames: TListBox
  end
  object qryPatients: TFDQuery
    SQL.Strings = (
      'SELECT ID, FULL_NAME, WARD FROM PATIENT')
    object qryPatientsFULL_NAME: TStringField
      FieldName = 'FULL_NAME'
    end
    object qryPatientsWARD: TStringField
      FieldName = 'WARD'
    end
  end
end
