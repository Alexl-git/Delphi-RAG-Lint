object frmBars: TfrmBars
  object BarManager: TdxBarManager
    Bars = <
      item
        ItemLinks = <
          item
            ItemName = 'btnCopy'
          end
          item
            ItemName = 'btnContents'
          end>
      end
      item
        ItemLinks = <
          item
            ItemName = 'btnCut'
          end>
      end>
    object btnCopy: TdxBarButton
      Caption = '&Copy'
    end
    object btnContents: TdxBarButton
      Caption = '&Contents'
    end
    object btnCut: TdxBarButton
      Caption = '&Cut'
    end
  end
end
