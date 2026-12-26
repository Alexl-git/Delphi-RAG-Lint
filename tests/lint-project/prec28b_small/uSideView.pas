unit uSideView;

{ rtti-unavailable: TSide is an enum here and a record in another unit, so nothing says the property is lost (PREC28-B). }

interface

uses
  System.Classes, uSideEnum, uSideRecord;

type
  TSideView = class(TComponent)
  private
    FSide: uSideEnum.TSide;
    FSpan: TSpan;
  published
    property Side: TSide read FSide write FSide;
    property Span: TSpan read FSpan write FSpan; // HIT
  end;

implementation

end.