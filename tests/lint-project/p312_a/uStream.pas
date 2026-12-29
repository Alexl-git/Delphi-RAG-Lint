unit uStream;

interface

uses
  System.Classes;

type
  TGauge = class(TComponent)
  private
    FInner: TGauge;
    FLimit: Integer;
    procedure ReadLimit(Reader: TReader);
    procedure WriteLimit(Writer: TWriter);
    function NextLimit: Integer;
  protected
    procedure DefineProperties(Filer: TFiler); override;
  public
    function Both: Integer;
  end;

implementation

procedure TGauge.ReadLimit(Reader: TReader);
begin
  FLimit := Reader.ReadInteger;
end;

procedure TGauge.WriteLimit(Writer: TWriter);
begin
  Writer.WriteInteger(FLimit);
end;

function TGauge.NextLimit: Integer;
begin
  Inc(FLimit);
  Result := FLimit;
end;

procedure TGauge.DefineProperties(Filer: TFiler);
begin
  inherited;
  Filer.DefineProperty('Limit', FInner.ReadLimit, FInner.WriteLimit, FInner.FLimit > 0); // OK evaluation-order-dependence
end;

function TGauge.Both: Integer;
begin
  Result := NextLimit() * 2 - NextLimit(); // HIT evaluation-order-dependence
end;

end.
