inherited HeirForm: THeirForm
  Caption = 'Heir'
  inherited BasePanel: TPanel
    Width = 200
    object OwnEdit: TEdit
      Left = 4
      Top = 4
      Width = 50
      Height = 21
      TabOrder = 0
    end
  end
  inline PartFrame: TPartFrame
    Left = 10
    Top = 90
    inherited PartLabel: TLabel
      Caption = 'Changed'
    end
  end
end
