unit uData;

{ dataset-active-in-form: in uData.dfm a component with Hit in its name must be reported, every other one must not. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrders = class(TFDQuery)
  end;

  TBuffer = class(TFDMemTable)
  end;

  TdmData = class(TComponent)
    conHitMain: TFDConnection;
    conDesign: TFDConnection;
    conClosed: TFDConnection;
    qryHitOrders: TFDQuery;
    qryHitOwnClass: TOrders;
    qryHitRunTime: TFDQuery;
    qryClosed: TFDQuery;
    qryDesign: TFDQuery;
    memRows: TFDMemTable;
    memOwn: TBuffer;
    cdsHitFetch: TClientDataSet;
    cdsRows: TClientDataSet;
    lnkPrinter: TPrinterLink;
    lnkQuery: TQueryLight;
    qryHitUnknown: TUnknownQuery;
    lnkUnknown: TUnknownLink;
  end;

implementation

{$R *.dfm}

end.
