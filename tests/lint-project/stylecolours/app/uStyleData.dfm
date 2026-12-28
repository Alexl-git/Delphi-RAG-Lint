object StyleData: TStyleData
  Height = 300
  Width = 300
  object HitStyle: TcxStyle
    AssignedValues = [svColor]
    Color = 13434879
  end
  object HitStyleText: TcxStyle
    AssignedValues = [svTextColor]
    TextColor = clNavy
  end
  object OkStyle: TcxStyle
    AssignedValues = [svColor, svTextColor]
    Color = 13434879
    TextColor = clBlack
  end
  object OkBackground: TcxStyle
    AssignedValues = [svColor]
    Color = 13434879
  end
  object Sheet: TcxGridTableViewStyleSheet
    Styles.Background = OkBackground
    Styles.Indicator = OkIndicator
    Styles.ContentEven = HitStyle
    Styles.BandBackground = HitStyle
  end
  object OkStyleRed: TcxStyle
    AssignedValues = [svTextColor]
    TextColor = clRed
  end
  object OkIndicator: TcxStyle
    AssignedValues = [svColor, svTextColor]
    Color = clAqua
    TextColor = clTeal
  end
  object OkHidden: TcxStyle
    AssignedValues = [svColor, svTextColor]
    Color = clWhite
    TextColor = clWhite
  end
  object LowStyle: TcxStyle
    AssignedValues = [svColor, svTextColor]
    Color = clSilver
    TextColor = clGray
  end
end
