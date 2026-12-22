object frmP151Host: TfrmP151Host
  object btnLate: TButton
    Caption = 'Late &route'
    OnClick = btnLateClick
  end
  object btnLate2: TButton
    Action = actLate2
    OnClick = btnLate2Click
  end
  object alHost: TActionList
    object actLate2: TAction
      Caption = 'Late &two'
    end
    object actLate3: TAction
      Caption = 'Late &three'
    end
  end
end
