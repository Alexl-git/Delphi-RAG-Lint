unit Vcl.ExtCtrls;

interface

uses
  Vcl.Controls, Vcl.StdCtrls;

type
  TCustomRadioGroup = class(TCustomGroupBox)
  end;
  TRadioGroup = class(TCustomRadioGroup)
  published
    property Caption;
    property Font;
    property ItemIndex: Integer read FItemIndex write FItemIndex default -1;
  end;

implementation

end.
