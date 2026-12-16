inherited frmInhChild: TfrmInhChild
  Caption = 'Descendant'
  TextHeight = 15
  inherited cxGrid1: TcxGrid
    inherited tvOrders: TcxGridDBTableView
      OnKeyPress = tvOrdersKeyPress
      OnMouseDown = tvOrdersMouseDown
      inherited tvOrdersQTY: TcxGridDBColumn
        Width = 99
      end
      inherited tvOrdersNOTE: TcxGridDBColumn
        OnGetDisplayText = tvOrdersNOTEGetDisplayText
      end
      object tvOrdersTOTAL: TcxGridDBColumn
        DataBinding.FieldName = 'TOTAL'
      end
    end
  end
end
