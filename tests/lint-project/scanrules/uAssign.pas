unit uAssign;

interface

uses
  System.Classes;

type
  TPreviewControl = class(TCustomControl)
  end;

  TFontData = class(TPersistent)
  private
    FName: string;
    FSize: Integer;
    FColor: Integer;
    FAngle: Integer;
    FUsed: Integer;
    FNote: string;
    FUnread: Integer;
    FMeasured: Integer;
    FSlant: Integer;
    FPass: Integer;
    FTag: Integer;
    FHost: TPreviewControl;
    FMenu: TPopupMenu;
    FOnChange: TNotifyEvent;
  public
    procedure Assign(Source: TPersistent); override;
    { reported once, in Assign }
    function Clone: TFontData;
    procedure Draw;
    { TShownFont publishes it }
    property Angle: Integer read FAngle write FAngle;
    { nobody publishes it: the program sets it, the Object Inspector does not }
    property Pass: Integer read FPass write FPass;
  published
    property Name: string read FName write FName;
    property Size: Integer read FSize write FSize;
    property Color: Integer read FColor write FColor;
    property Slant: Integer read FSlant write FSlant;
    { a state: Draw counts it }
    property Used: Integer read FUsed write FUsed;
    { the comment in Assign names it }
    property Note: string read FNote write FNote;
    { references: the copy may stand on another form }
    property Host: TPreviewControl read FHost write FHost;
    property Menu: TPopupMenu read FMenu write FMenu;
    { a state: Draw computes it, through the property }
    property Measured: Integer read FMeasured write FMeasured;
    { nobody reads it }
    property Unread: Integer read FUnread write FUnread;
    property Tag: Integer read FTag write FTag;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  TShownFont = class(TFontData)
  published
    property Angle;
  end;

  TFull = class(TPersistent)
  private
    FLeft: Integer;
    FTop: Integer;
    FWide: Integer;
    FHigh: Integer;
    procedure CopyRest(ASource: TFull);
  public
    procedure Assign(Source: TPersistent); override;
  published
    property Left: Integer read FLeft write FLeft;
    property Top: Integer read FTop write FTop;
    property Wide: Integer read FWide write FWide;
    property High: Integer read FHigh write FHigh;
  end;

  { copies one of five: it is no copy routine of the whole class }
  TPart = class(TPersistent)
  private
    FOne: Integer;
    FTwo: Integer;
    FThree: Integer;
    FFour: Integer;
    FFive: Integer;
  public
    procedure Assign(Source: TPersistent); override;
  published
    property One: Integer read FOne write FOne;
    property Two: Integer read FTwo write FTwo;
    property Three: Integer read FThree write FThree;
    property Four: Integer read FFour write FFour;
    property Five: Integer read FFive write FFive;
  end;

implementation

procedure TFontData.Assign(Source: TPersistent); // HIT
begin
  { Note belongs to the original only }
  FName := TFontData(Source).Name;
  Size := TFontData(Source).Size;
  FColor := TFontData(Source).FColor;
end;

function TFontData.Clone: TFontData;
begin
  Result := TFontData.Create;
  Result.Assign(Self);
end;

procedure TFontData.Draw;
begin
  FUsed := FUsed + FAngle + FSlant + FPass;
  Measured := FSize * 2;
  if FMeasured > 9 then
    FUsed := 0;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TFull.CopyRest(ASource: TFull);
begin
  FHigh := ASource.FHigh;
end;

procedure TFull.Assign(Source: TPersistent);
begin
  FLeft := TFull(Source).FLeft;
  FTop := TFull(Source).FTop;
  FWide := TFull(Source).FWide;
  CopyRest(TFull(Source));
end;

procedure TPart.Assign(Source: TPersistent);
begin
  FOne := TPart(Source).FOne;
end;

end.
