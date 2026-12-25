object frmChoices: TfrmChoices
  Caption = 'Choices'
  object grpKinds: TGroupBox
    Caption = 'Kinds'
    object chkFirst: TCheckBox
      Caption = 'First'
    end
    object chkSecond: TCheckBox
      Caption = 'Second'
    end
  end
  object edtCount: TEdit
    Text = '1'
  end
  object udCount: TUpDown
    Associate = edtCount
  end
  object btnIdle: TButton
    Caption = 'Idle'
  end
  object rbLate: TRadioButton
    Caption = 'Late'
  end
  object edtForgotten: TEdit
    Text = ''
  end
end
