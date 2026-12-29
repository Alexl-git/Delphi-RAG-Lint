unit uParts;

interface

uses
  System.Classes;

type
  TPart = class(TComponent)
  private
    FPartner: TComponent;
  published
    property Partner: TComponent read FPartner write FPartner;
  end;

  { one form has one of them: without the field a form file that keeps the object does not load }
  TLoner = class(TComponent)
  end;

implementation

end.
