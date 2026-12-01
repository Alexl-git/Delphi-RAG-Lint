unit uLookups;

interface

uses
  System.SysUtils, System.Classes, FireDAC.Stan.Intf, FireDAC.Comp.Client;

type
  TdmlSystemLookup = class(TDataModule)
    FDConnection1: TFDConnection;
    tblLookupCUSTOMER: TFDTable;
  private
  public
  end;

var
  dmlSystemLookup: TdmlSystemLookup;

implementation

{%CLASSGROUP 'Vcl.Controls.TControl'}

{$R *.dfm}

end.
