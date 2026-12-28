unit uCases;

interface

uses
  Data.DB;

type
  TCpu = record
    VendorString: array[0..11] of AnsiChar;
  end;

function KindOf(AItem: TObject): Integer;
function PlaceOf(const ACpu: TCpu): Integer;
function StepOf(AKind: Integer): string;

implementation

uses
  uNames;

function KindOf(AItem: TObject): Integer;
begin
  if AItem.ClassType = TField then // OK prefer-case
    Result := 1
  else if AItem.ClassType = TDataSet then
    Result := 2
  else if AItem.ClassType = TDataSource then
    Result := 3
  else
    Result := 0;
end;

function PlaceOf(const ACpu: TCpu): Integer;
begin
  if ACpu.VendorString = VendorFirst then // OK prefer-case
    Result := 1
  else if ACpu.VendorString = VendorSecond then
    Result := 2
  else if ACpu.VendorString = VendorThird then
    Result := 3
  else
    Result := 0;
end;

function StepOf(AKind: Integer): string;
begin
  if AKind = StepFirst then // HIT prefer-case
    Result := 'one'
  else if AKind = StepSecond then
    Result := 'two'
  else if AKind = StepThird then
    Result := 'three'
  else
    Result := '';
end;

end.
