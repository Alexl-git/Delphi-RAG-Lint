object frmCanvas: TfrmCanvas
  Left = 0
  Top = 0
  OnPaint = FormPaint
  object pbView: TPaintBox
    OnPaint = pbViewPaint
  end
  object pbPlain: TPaintBox
  end
  object gauMain: TGauge
  end
  object memLog: TMemo
  end
  object plaMain: TPlate
    OnPaint = plaMainPaint
  end
  object pnlSide: TPanel
    object pbSide: TPaintBox
      OnPaint = pbSidePaint
    end
  end
  object qryItems: TDataSet
  end
end
