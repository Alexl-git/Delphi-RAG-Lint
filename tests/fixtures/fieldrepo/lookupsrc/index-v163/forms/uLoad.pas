unit uLoad;

{ Two table loaders the resolver auto-detects (spec 2.4: a load command, one dataset parameter that
  LoadFromStream fills). LoadOne builds its payload with the TABLE= / WHERE= markers right before its
  parameters (X6-2 proves the roles); LoadTwo hides them behind Build (roles stay guessed). }

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TCommandID = (cmdNone, cmdTableLoad);

procedure LoadOne(pDataset: TFDMemTable; const pTable, pWhere: string);
procedure LoadTwo(pDataset: TFDMemTable; const pTable, pWhere: string);

implementation

procedure Send(pCmd: TCommandID; const pPayload: string);
begin
end;

function Build(const pA, pB: string): string;
begin
  Result := pA + pB;
end;

procedure LoadOne(pDataset: TFDMemTable; const pTable, pWhere: string);
var
  VPayload: string;
begin
  VPayload := 'TABLE=' + pTable + '|BLOBS=0|WHERE=' + pWhere;
  Send(cmdTableLoad, VPayload);
  pDataset.LoadFromStream(nil);
end;

procedure LoadTwo(pDataset: TFDMemTable; const pTable, pWhere: string);
var
  VPayload: string;
begin
  VPayload := Build(pTable, pWhere);
  Send(cmdTableLoad, VPayload);
  pDataset.LoadFromStream(nil);
end;

end.
