unit Vcl.Buttons;

interface

uses
  Vcl.StdCtrls;

type
  TBitBtn = class(TButton)
  published
    property Caption;
    property Font;
    property Glyph: Integer;
    property WordWrap;
  end;

implementation

end.
