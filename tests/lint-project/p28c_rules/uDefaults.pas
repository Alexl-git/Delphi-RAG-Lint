unit uDefaults;

interface

uses
  System.Classes;

type
  TTurn = (tuNone, tuLeft, tuRight);

const
  START_TURN = tuNone;

type
  TKnob = class(TComponent)
  private
    FTurn: TTurn;
    FStart: TTurn;
    FEnd: TTurn;
    FKind: TTurn;
    FReady: Boolean;
    FLoud: Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    constructor CreateKind(AOwner: TComponent; Kind: TTurn);
    property Ready: Boolean read FReady write FReady default True;
  published
    property Turn: TTurn read FTurn write FTurn default START_TURN;
    property Start: TTurn read FStart write FStart default tuLeft; // HIT
    property Last: TTurn read FEnd write FEnd default tuRight;
    property Loud: Boolean read FLoud write FLoud default True; // HIT
  end;

  TKindKnob = class(TComponent)
  private
    FKind: TTurn;
  public
    constructor Create(AOwner: TComponent; Kind: TTurn); reintroduce;
  published
    property Kind: TTurn read FKind write FKind default tuNone;
  end;

function FirstTurn: TTurn;

implementation

function FirstTurn: TTurn;
begin
  Result := tuRight;
end;

constructor TKnob.Create(AOwner: TComponent);
begin
  inherited;
  FTurn := tuNone;
  FStart := tuRight;
  FEnd := FirstTurn;
end;

constructor TKnob.CreateKind(AOwner: TComponent; Kind: TTurn);
begin
  Create(AOwner);
  FKind := Kind;
end;

constructor TKindKnob.Create(AOwner: TComponent; Kind: TTurn);
begin
  inherited Create(AOwner);
  FKind := Kind;
end;

end.