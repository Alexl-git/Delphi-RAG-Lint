unit Twins;

interface

type
  TRoot = class
  end;

  TBase = class(TRoot)
  protected
    FSeen: Integer;
  public
    constructor Make(ASeen: Integer);
    procedure Ping; virtual;
    property Seen: Integer read FSeen write FSeen;
  end;

  TSame = type TBase;
  TAgain = type TSame;
  TWeak = TSame;

  TChild = class(TSame)
    procedure Ping; override;
    procedure Tick;
  end;

  TSpot = record
    X: Integer;
    procedure Move;
  end;
  TPlace = type TSpot;

  ISvc = interface
    procedure Serve;
  end;
  ISvcToo = type ISvc;

  TBaseHelper = class helper for TBase
    procedure Assist;
  end;

  TCount = type Integer;

  TSink = class
    procedure Take(AItem: TBase); overload;
    procedure Take(AItem: TObject); overload;
    procedure Keep(AItem: TBase); overload;
    procedure Keep(AItem: TSame); overload;
    procedure Far(AItem: TRoot); overload;
    procedure Far(AItem: TObject); overload;
  end;

procedure Run(ASame: TSame; AAgain: TAgain; AWeak: TWeak; AChild: TChild; APlace: TPlace; const ASvc: ISvcToo; ASink: TSink);

implementation

constructor TBase.Make(ASeen: Integer);
begin
  FSeen := ASeen;
end;

procedure TBase.Ping;
begin
end;

procedure TChild.Ping;
begin
  inherited;
  inherited Ping;
end;

procedure TChild.Tick;
begin
  FSeen := 1;
  Seen := 2;
end;

procedure TSpot.Move;
begin
end;

procedure TBaseHelper.Assist;
begin
end;

procedure TSink.Take(AItem: TBase);
begin
end;

procedure TSink.Take(AItem: TObject);
begin
end;

procedure TSink.Keep(AItem: TBase);
begin
end;

procedure TSink.Keep(AItem: TSame);
begin
end;

procedure TSink.Far(AItem: TRoot);
begin
end;

procedure TSink.Far(AItem: TObject);
begin
end;

procedure Run(ASame: TSame; AAgain: TAgain; AWeak: TWeak; AChild: TChild; APlace: TPlace; const ASvc: ISvcToo; ASink: TSink);
begin
  ASink.Far(ASame);
  ASink.Far(AChild);
  ASame.Ping;
  ASame.Seen := 3;
  AAgain.Ping;
  AWeak.Ping;
  AChild.Seen := 4;
  APlace.Move;
  APlace.X := 5;
  ASvc.Serve;
  TSame.Make(6).Ping;
  ASink.Take(ASame);
  ASink.Take(AChild);
  ASink.Take(AWeak);
  ASink.Take(TBase(ASame));
  ASink.Keep(ASame);
  ASink.Keep(TBase(ASame));
  TBase(ASame).Assist;
  ASame.Free;
end;

end.