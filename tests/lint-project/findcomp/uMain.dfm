object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'Main'
  ClientHeight = 200
  ClientWidth = 300
  OnCreate = FormCreate
  OnShow = FormShow
  object OkCaption: TLabel
    Left = 8
    Top = 8
    Width = 40
    Height = 13
    Caption = 'Caption'
  end
  object OkBevel: TBevel
    Left = 8
    Top = 30
    Width = 200
    Height = 2
  end
  inline PartHere: TPart
    Left = 8
    Top = 40
    Width = 200
    Height = 60
    inherited OkInPart: TLabel
      Width = 60
    end
  end
end
