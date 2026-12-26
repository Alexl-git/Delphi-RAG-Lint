unit Data.DB;

{ A small stand-in for the unit of the VCL. }

interface

uses
  System.Classes;

type
  TDataSet = class(TComponent)
  published
    property Active: Boolean;
  end;

  TCustomConnection = class(TComponent)
  published
    property Connected: Boolean;
  end;

implementation

end.
