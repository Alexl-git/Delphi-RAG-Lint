object WebModuleRoutes: TWebModuleRoutes
  OldCreateOrder = False
  Actions = <
    item
      Default = True
      Name = 'FireAny'
      PathInfo = '/any'
      OnAction = FireAnyAction
    end
    item
      MethodType = mtGet
      Name = 'QuietGet'
      PathInfo = '/orders'
      OnAction = FireAnyAction
    end
    item
      MethodType = mtPost
      Name = 'QuietPost'
      PathInfo = '/orders'
      OnAction = FireAnyAction
    end
    item
      MethodType = mtAny
      Name = 'FireExplicit'
      PathInfo = '/explicit'
      OnAction = FireAnyAction
    end
    item
      Enabled = False
      Name = 'QuietDisabled'
      PathInfo = '/off'
      OnAction = FireAnyAction
    end>
  Height = 230
  Width = 415
  object ActionList1: TActionList
    Left = 40
    Top = 24
    object Action1: TAction
      Caption = 'Quiet'
    end
  end
  object Columns1: TcxGridDBBandedTableView
    Columns = <
      item
        Name = 'QuietColumn'
        Width = 80
      end>
  end
end