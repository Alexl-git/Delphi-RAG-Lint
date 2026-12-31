inherited TextMainForm: TTextMainForm
  Caption = 'Orders of today'
  inherited btnOk: TButton
    Caption = '&Save'
  end
  object pnlTop: TPanel
    Caption = 'pnlTop'
    object Label1: TLabel
      Caption = 'Label1'
    end
    object lblPrice: TLabel
      Caption = 'Price in '#8364', don'#39't round'#13#10'second line'
    end
    object cbColour: TComboBox
      Text = 'Red'
      Items.Strings = (
        'Red'
        'Gr'#252'n'
        'Red'
        '12')
    end
  end
  object grdOrders: TDBGrid
    TitleFont.Name = 'Segoe UI'
    Columns = <
      item
        Expanded = False
        FieldName = 'QTY'
        Title.Caption = 'Quantity'
      end
      item
        Expanded = False
        FieldName = 'PRICE'
        Title.Caption = '=Price'
      end>
  end
  object colPrice: TcxGridDBColumn
    Caption = 'Unit price'
    DataBinding.FieldName = 'PRICE'
    PropertiesClassName = 'TcxImageComboBoxProperties'
    Properties.Items = <
      item
        Description = 'Cheap'
        Value = 'C'
      end>
    Properties.NullText = 'no price'
  end
  object sbStatus: TStatusBar
    Panels = <
      item
        Text = 'Ready'
      end
      item
        Text = 'Offline'
      end>
  end
  inline fraShip: TAddressFrame
    inherited lblStreet: TLabel
      Caption = 'Ship to street'
    end
  end
  inline fraBill: TAddressFrame
  end
  object qryOrders: TFDQuery
    SQL.Strings = (
      'SELECT QTY'
      'FROM ORDERS')
    object qryOrdersQTY: TIntegerField
      DisplayLabel = 'Pieces'
      FieldName = 'QTY'
      DisplayFormat = '0 pcs'
    end
  end
  object conMain: TFDConnection
    Params.Strings = (
      'User_Name=SYSDBA'
      'Password=masterkey')
  end
  object dlgOpen: TOpenDialog
    Filter = 'Text files|*.txt'
  end
end
