object frmWait: TfrmWait
  Left = 0
  Top = 0
  Caption = 'frmWait'
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  object btnCopy: TButton
    OnClick = btnCopyClick
  end
  object btnTwo: TButton
    OnClick = btnTwoClick
  end
  object btnThread: TButton
    OnClick = btnThreadClick
  end
  object btnHandle: TButton
    OnClick = btnHandleClick
  end
  object btnParam: TButton
    OnClick = btnParamClick
  end
  object btnConst: TButton
    OnClick = btnConstClick
  end
  object btnDirect: TButton
    OnClick = btnDirectClick
  end
  object btnShort: TButton
    OnClick = btnShortClick
  end
  object btnShortParam: TButton
    OnClick = btnShortParamClick
  end
  object btnShortConst: TButton
    OnClick = btnShortConstClick
  end
  object btnPoll: TButton
    OnClick = btnPollClick
  end
  object btnBackground: TButton
    OnClick = btnBackgroundClick
  end
  object btnPumped: TButton
    OnClick = btnPumpedClick
  end
  object btnAware: TButton
    OnClick = btnAwareClick
  end
  object btnOther: TButton
    OnClick = btnOtherClick
  end
  object btnDeep: TButton
    OnClick = btnDeepClick
  end
  object btnSix: TButton
    OnClick = btnSixClick
  end
  object btnMutex: TButton
    OnClick = btnMutexClick
  end
  object btnAgain: TButton
    OnClick = btnAgainClick
  end
  object btnDeadCall: TButton
    OnClick = btnDeadCallClick
  end
  object btnDeadWait: TButton
    OnClick = btnDeadWaitClick
  end
  object btnAfterExit: TButton
    OnClick = btnAfterExitClick
  end
  object btnMaybe: TButton
    OnClick = btnMaybeClick
  end
  object btnElse: TButton
    OnClick = btnElseClick
  end
  object srvData: TIdTCPServer
    OnConnect = srvDataConnect
  end
end
