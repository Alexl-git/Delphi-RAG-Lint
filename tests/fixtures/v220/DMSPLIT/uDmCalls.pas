unit uDmCalls;

{ D04 fixture: datasets no other unit names through the module; the forms call its methods instead (the signature
  comes from the callers of the routines). }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TDmCalls = class(TDataModule)
    conC: TFDConnection;
    qryP: TFDQuery;
    qryQ: TFDQuery;
  public
    function FindP(pId: Integer): Boolean;
    function FindQ(pId: Integer): Boolean;
  end;

var
  DmCalls: TDmCalls;

implementation

{$R *.dfm}

function TDmCalls.FindP(pId: Integer): Boolean;
begin
  Result:= qryP.Locate('ID', pId, []);
end;

function TDmCalls.FindQ(pId: Integer): Boolean;
begin
  Result:= qryQ.Locate('ID', pId, []);
end;

end.
