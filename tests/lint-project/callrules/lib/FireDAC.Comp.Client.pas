unit FireDAC.Comp.Client;

{ A small stand-in for the unit of FireDAC, with other components that have a property Active. }

interface

uses
  System.Classes, Data.DB;

type
  TFDCustomConnection = class(TCustomConnection)
  end;

  TFDConnection = class(TFDCustomConnection)
  end;

  TFDDataSet = class(TDataSet)
  end;

  TFDCustomMemTable = class(TFDDataSet)
  end;

  TFDMemTable = class(TFDCustomMemTable)
  end;

  TFDQuery = class(TFDDataSet)
  end;

  TClientDataSet = class(TDataSet)
  end;

  TPrinterLink = class(TComponent)
  published
    property Active: Boolean;
  end;

  { no dataset, although the name says query }
  TQueryLight = class(TComponent)
  published
    property Active: Boolean;
  end;

implementation

end.
