unit FieldOwnedKinds;

{ field-object-overwritten on a type name two units declare, on a type no index knows, and through a var parameter. }

interface

uses
  PictureClass, VendorStreams;

type
  TRow = class
  private
    FPicture: TPicture;
    FStream: TVendorStream;
    FPanel: TVendorPanel;
    FCount: Integer;
    FRead: TPicture;
    FInPlace: TPicture;
    FFreed: TPicture;
    FMaybe: TPicture;
    FTested: TPicture;
    FNever: TPicture;
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetPicture(AValue: TPicture);
    procedure SetStream(AValue: TVendorStream);
    procedure SetPanel(AValue: TVendorPanel);
    function Reader(AReader: TReader): Boolean;
  end;

implementation

constructor TRow.Create;
begin
  inherited Create;
  FPicture := TPicture.Create;
  FStream := TVendorStream.Create;
  FPanel := TVendorPanel.Create(Self);
  FRead := TPicture.Create;
  FInPlace := TPicture.Create;
  FFreed := TPicture.Create;
  FMaybe := TPicture.Create;
  FTested := TPicture.Create;
end;

destructor TRow.Destroy;
begin
  FPicture.Free;
  FStream.Free;
  FPanel.Free;
  FRead.Free;
  FInPlace.Free;
  FFreed.Free;
  FMaybe.Free;
  FTested.Free;
  FNever.Free;
  inherited Destroy;
end;

procedure TRow.SetPicture(AValue: TPicture);
begin
  FPicture := AValue; // FIRE field-object-overwritten
end;

procedure TRow.SetStream(AValue: TVendorStream);
begin
  FStream := AValue; // FIRE field-object-overwritten
end;

procedure TRow.SetPanel(AValue: TVendorPanel);
begin
  FPanel := AValue; // NEAR-MISS an unknown type built with an argument may have an owner
end;

function TRow.Reader(AReader: TReader): Boolean;
begin
  Result := AReader.Read(FCount); // NEAR-MISS a number
  Result := Result and AReader.Read(FRead); // FIRE field-object-overwritten
  Result := Result and AReader.ReadInPlace(FInPlace); // NEAR-MISS the object is kept
  Result := Result and AReader.ReadFreed(FFreed); // NEAR-MISS the routine frees it first
  Result := Result and AReader.ReadMaybe(FMaybe); // NEAR-MISS only when it is nil
  Result := Result and AReader.Read(FNever); // NEAR-MISS nothing created it before
  if FTested = nil then
    Result := Result and AReader.Read(FTested); // NEAR-MISS tested for nil
end;

end.
