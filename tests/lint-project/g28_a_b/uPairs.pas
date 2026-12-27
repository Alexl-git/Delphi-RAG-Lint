unit uPairs;

interface

uses System.Classes, FireDAC.Comp.Client;
type
  TReader = class
    constructor Create(AList: TStrings);
    procedure Read;
  end;
  THolder = class
    procedure Fill;
    function Open: TStringList;
    procedure Report;
    procedure Arms(AList: TStrings; AFast: Boolean);
  end;
implementation
constructor TReader.Create(AList: TStrings);
begin
  inherited Create;
  AList.Add('r');
end;
procedure TReader.Read; begin end;
procedure THolder.Fill;
var W: TReader; AList: TStringList;
begin
  AList := TStringList.Create;
  AList.BeginUpdate; // HIT begin-end-pair-not-in-finally
  W := TReader.Create(AList);
  W.Read;
  W.Free;
end;
function THolder.Open: TStringList;
var AList: TStringList;
begin
  AList := TStringList.Create;
  AList.BeginUpdate; // HIT begin-end-pair-not-in-finally
  AList.Add('x');
  Result := AList;
end;
procedure THolder.Report;
var Q: TFDQuery; ATrans: TFDTransaction;
begin
  ATrans := TFDTransaction.Create(nil);
  ATrans.StartTransaction; // HIT begin-end-pair-not-in-finally
  Q := TFDQuery.Create(ATrans);
  Q.ExecSQL;
  Q.Free;
end;
procedure THolder.Arms(AList: TStrings; AFast: Boolean);
begin
  if AFast then
  begin
    AList.BeginUpdate; // HIT begin-end-pair-not-in-finally
    AList.Add('x');
  end
  else
  begin
    AList.Add('y');
    AList.EndUpdate;
  end;
end;

end.
