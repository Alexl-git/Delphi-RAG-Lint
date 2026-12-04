object FrmHot: TFrmHot
  Left = 0
  Top = 0
  OnCreate = FormCreate
  OnPaint = FormPaint
  object Grid1: TStringGrid
    Left = 8
    Top = 8
    OnDrawCell = OnRowCheck
  end
  object btnShow: TButton
    Left = 8
    Top = 200
    OnClick = ShowDetail
  end
  object Timer1: TTimer
    OnTimer = Timer1Timer
  end
end