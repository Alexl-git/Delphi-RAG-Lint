unit RzPanel;

interface

uses
  System.Classes, Vcl.Controls;

type
  TAlignment = (taLeftJustify, taRightJustify, taCenter);
  TRzGroupBoxStyle = (gsStandard, gsCustom, gsTopLine, gsFlat, gsBanner, gsUnderline);
  TCustomPanel = class(TCustomControl)
  end;
  TRzCustomPanel = class(TCustomPanel)
  end;
  TRzCustomGroupBox = class(TRzCustomPanel)
  protected
    property Alignment: TAlignment read FAlignment write FAlignment default taLeftJustify;
    property CaptionFont: TFont read FCaptionFont write FCaptionFont;
    property GroupStyle: TRzGroupBoxStyle read FGroupStyle write FGroupStyle default gsFlat;
    property ShowCheckBox: Boolean read FShowCheckBox write FShowCheckBox default False;
  end;
  TRzGroupBox = class(TRzCustomGroupBox)
  published
    property Alignment;
    property Caption;
    property CaptionFont;
    property Font;
    property GroupStyle;
    property ShowCheckBox;
  end;

implementation

end.