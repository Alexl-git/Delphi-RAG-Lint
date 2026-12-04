object OnChgFrm: TOnChgFrm
  Left = 0
  Top = 0
  Caption = 'OnChgFrm'
  object Edit1: TEdit
    Left = 8
    Text = 'Edit1'
    OnChange = Edit1Change
  end
  object Edit2: TEdit
    Left = 8
    Text = 'Edit2'
    OnChange = Edit2Change
  end
  object Edit3: TEdit
    Left = 8
    Text = 'Edit3'
    OnChange = Edit3Change
  end
  object Edit4: TEdit
    Left = 8
    Text = 'Edit4'
    OnChange = Edit4Change
  end
  object Edit5: TEdit
    Left = 8
    Text = 'Edit5'
  end
  object Edit6: TEdit
    Left = 8
    Text = 'Edit6'
    OnChange = Edit6Change
  end
  object Chk: TCheckBox
    Left = 8
    Caption = 'Chk'
    OnClick = ChkClick
  end
  object cxEdit7: TcxTextEdit
    Left = 8
    Properties.OnChange = cxEdit7PropertiesChange
    Text = 'cxEdit7'
  end
end
