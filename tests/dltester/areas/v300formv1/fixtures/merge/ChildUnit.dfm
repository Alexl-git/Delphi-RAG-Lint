inherited ChildForm: TChildForm
  Caption = 'Child'
  ClientWidth = 400
  TextHeight = 13
  inherited BasePanel: TPanel
    Width = 400
    inherited MovedButton: TButton
      Left = 200
      Visible = False
    end
    object NewEdit: TEdit
      Left = 300
      Top = 8
      Width = 60
      Height = 21
      TabOrder = 2
    end
  end
  inherited BasePart: TPartFrame
    Top = 70
    inherited PartLabel: TLabel
      Left = 20
    end
    inherited PartInner: TInnerFrame
      inherited InnerEdit: TEdit
        Width = 33
      end
    end
  end
  inherited GoneButton: TButton
    Left = 1
  end
  inline SecondPart: TPartFrame
    Left = 200
    Top = 70
    TabOrder = 2
    inherited PartLabel: TLabel
      Caption = 'Second'
    end
  end
end
