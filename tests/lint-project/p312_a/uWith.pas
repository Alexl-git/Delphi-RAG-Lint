unit uWith;

interface

uses
  System.Classes;

type
  TLayers = class
  private
    FItems: TList;
  public
    constructor Create;
    destructor Destroy; override;
  end;

  TLayer = class
  public
    Size: Integer;
    constructor Create(const AOwner: TLayers);
  end;

  TReport = class
  public
    Lines: Integer;
    constructor Create(const ATitle: string);
  end;

procedure Draw(const ALayers: TLayers);

implementation

constructor TLayers.Create;
begin
  inherited Create;
  FItems := TList.Create;
end;

destructor TLayers.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

constructor TLayer.Create(const AOwner: TLayers);
begin
  inherited Create;
  AOwner.FItems.Add(Self);
end;

constructor TReport.Create(const ATitle: string);
begin
  inherited Create;
  Lines := Length(ATitle);
end;

procedure Draw(const ALayers: TLayers);
begin
  with TLayer.Create(ALayers) do // OK with-on-temporary
    Size := 2;
  with TReport.Create('today') do // HIT with-on-temporary
    Lines := 2;
end;

end.
