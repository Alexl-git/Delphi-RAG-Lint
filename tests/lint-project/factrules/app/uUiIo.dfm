object frmIo: TfrmIo
  Left = 0
  Top = 0
  object pbxPaint: TPaintBox
    OnPaint = pbxPaintPaint
  end
  object pbxCached: TPaintBox
    OnPaint = pbxCachedPaint
  end
  object edtName: TEdit
    OnChange = edtNameChange
  end
  object edtKey: TEdit
    OnKeyDown = edtKeyKeyDown
  end
  object cmbFile: TComboBox
    OnChange = cmbFileChange
  end
  object tmrPoll: TTimer
    Interval = 2000
    OnTimer = tmrPollTimer
  end
  object tmrSlow: TTimer
    Interval = 3600000
    OnTimer = tmrSlowTimer
  end
  object tmrOnce: TTimer
    OnTimer = tmrOnceTimer
  end
  object tmrAgain: TTimer
    OnTimer = tmrAgainTimer
  end
  object tmrAsync: TTimer
    OnTimer = tmrAsyncTimer
  end
  object tmrError: TTimer
    OnTimer = tmrErrorTimer
  end
  object tmrOpen: TTimer
    OnTimer = tmrOpenTimer
  end
  object tmrTest: TTimer
    OnTimer = tmrTestTimer
  end
  object btnLoad: TButton
    OnClick = btnLoadClick
  end
  object qryRows: TFDQuery
    AfterScroll = qryRowsAfterScroll
  end
  object qryLoad: TFDQuery
    AfterScroll = qryLoadAfterScroll
  end
end
