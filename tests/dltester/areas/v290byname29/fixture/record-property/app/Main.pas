// rtti-unavailable: 1
unit Main;

{ TRange is a record in Types, which a form file cannot hold; the TRange of the stranger is an enum. }

interface

uses
  System.Classes,
  Types;

type
  TPager = class(TComponent)
  strict private
    FRange: TRange;
  published
    property Range: TRange read FRange write FRange;
  end;

implementation

end.
