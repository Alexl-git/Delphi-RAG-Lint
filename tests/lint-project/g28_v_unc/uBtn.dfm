object FBtn: TFBtn
  object btnSave: TButton
    Caption = 'Save'
  end
  object chkFast: TCheckBox
    Caption = 'Fast'
  end
  object rbLate: TRadioButton
    Caption = 'Late'
  end
  object btnOther: TButton
    Caption = 'Other'
    OnClick = btnOtherClick
  end
end