object MainForm: TMainForm
  Left = 0
  object HitDefault: TPanel
    Left = 8
  end
  object HitLowered: TPanel
    Left = 8
    BevelOuter = bvLowered
  end
  object HitInner: TPanel
    Left = 8
    BevelInner = bvLowered
    BevelOuter = bvNone
  end
  object QuietNone: TPanel
    Left = 8
    BevelOuter = bvNone
  end
  object QuietSpace: TPanel
    Left = 8
    BevelOuter = bvSpace
  end
  object HitKindOfPanel: TPanel
    Left = 8
    BevelKind = bkSoft
    BevelOuter = bvNone
  end
  object QuietThinLine: TPanel
    Left = 8
    BevelKind = bkFlat
    BevelOuter = bvNone
  end
  object QuietInCode: TPanel
    Left = 8
  end
  object HitPlain: TPlainPanel
    Left = 8
  end
  object HitLoud: TLoudPanel
    Left = 8
  end
  object HitNamed: TNamedPanel
    Left = 8
  end
  object QuietNamed: TNamedFrame
    Left = 8
    BorderOuter = fsNone
  end
  object QuietFlat: TFlatPanel
    Left = 8
  end
  object QuietFlatter: TFlatterPanel
    Left = 8
  end
  object HitFlatRaised: TFlatPanel
    Left = 8
    BevelOuter = bvRaised
  end
  object QuietConstructor: TSilentPanel
    Left = 8
  end
  object QuietPainted: TPaintedPanel
    Left = 8
  end
  object HitFramed: TFramedPanel
    Left = 8
  end
  object QuietGhost: TGhostPanel
    Left = 8
  end
  object QuietGhostWritten: TGhostPanel
    Left = 8
    BevelOuter = bvRaised
  end
  object QuietNoClass: TNowherePanel
    Left = 8
    BevelOuter = bvRaised
  end
  object HitLine: TBevel
    Left = 8
    Shape = bsTopLine
  end
  object HitOwnLine: TOwnBevel
    Left = 8
  end
  object QuietSpacer: TBevel
    Left = 8
    Shape = bsSpacer
  end
  object QuietMemo: TMemo
    Left = 8
    BevelOuter = bvRaised
  end
  object HitMemo: TMemo
    Left = 8
    BevelKind = bkTile
  end
  object QuietFlatMemo: TMemo
    Left = 8
    BevelKind = bkFlat
  end
  object QuietNoEdges: TMemo
    Left = 8
    BevelEdges = []
    BevelKind = bkTile
  end
  object QuietNoCuts: TMemo
    Left = 8
    BevelInner = bvNone
    BevelKind = bkTile
    BevelOuter = bvNone
  end
  object HitBar: TControlBar
    Left = 8
  end
  object HitRaize: TRzPanel
    Left = 8
    BorderOuter = fsGroove
  end
  object HitRaizeDefault: TRzPanel
    Left = 8
  end
  object QuietRaize: TRzPanel
    Left = 8
    BorderOuter = fsNone
  end
  inline Part: TPart
    Left = 8
    inherited HitInPart: TPanel
      Left = 16
    end
  end
end
