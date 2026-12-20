unit dbform;

interface

uses
  System.Classes, FireDAC.Comp.Client, Data.Win.ADODB;

type
  TdmDb = class(TDataModule)
    FireEncrypt: TFDConnection;
    FireTrust: TFDConnection;
    FireAdo: TADOConnection;
    QuietSecure: TFDConnection;
    QuietLocal: TFDConnection;
    QuietSqlite: TFDConnection;
    QuietAdo: TADOConnection;
  end;

implementation

{$R *.dfm}

end.
