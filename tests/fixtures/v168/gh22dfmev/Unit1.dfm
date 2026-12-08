object Form1: TForm1
  Color = clBtnFace
  OnCreate = FormCreate
  object cds: TClientDataSet
    BeforeOpen = cdsBeforeOpen
    AfterScroll = cdsAfterScroll
  end
  object ds1: TDataSource
    DataSet = cds
  end
  object grid: TDBGrid
    DataSource = ds1
  end
  object ed1: TcxTextEdit
    Properties.OnChange = ed1Change
  end
  object comp: TMyLoader
    AfterLoaded = compAfterLoaded
  end
  object tmr: TMyTicker
    Tick = tmrTick
  end
end
