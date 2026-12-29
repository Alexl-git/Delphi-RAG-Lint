unit RzRadGrp;

interface

uses
  RzPanel;

type
  TRzCustomRadioGroup = class(TRzCustomGroupBox)
  end;
  TRzRadioGroup = class(TRzCustomRadioGroup)
  published
    property Caption;
    property Font;
    property GroupStyle;
  end;

implementation

end.