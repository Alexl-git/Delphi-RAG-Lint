unit uOrder;

interface

uses
  System.Classes, uOrderBase;

type
  { the plain case, over a class without a constructor }
  TSectorStore = class(TMiddle)
  private
    FExtra: Integer;
    FTotal: Integer;
  protected
    procedure Load; override;
  public
    constructor Create(ASize, AExtra: Integer);
  end;

  { a list that is not there yet }
  TListStore = class(TStore)
  private
    FNames: TStringList;
  protected
    procedure Load; override;
  public
    constructor Create(ASize: Integer);
    destructor Destroy; override;
  end;

  { the override tests the field }
  TTestedStore = class(TStore)
  private
    FNames: TStringList;
    FOther: TStringList;
    FReady: Boolean;
    FSum: Integer;
  protected
    procedure Load; override;
  public
    constructor Create(ASize: Integer);
  end;

  { an early return }
  TLeaveStore = class(TStore)
  private
    FExtra: Integer;
    FSum: Integer;
  protected
    procedure Load; override;
  public
    constructor Create(ASize, AExtra: Integer);
  end;

  { set before inherited }
  TEarlyStore = class(TStore)
  private
    FExtra: Integer;
    FSum: Integer;
  protected
    procedure Load; override;
  public
    constructor Create(ASize, AExtra: Integer);
  end;

  { the override sets it, or the constructor sets the value a new object has }
  TSelfStore = class(TStore)
  private
    FExtra: Integer;
    FZero: Integer;
    FSum: Integer;
  protected
    procedure Load; override;
  public
    constructor Create(ASize, AExtra: Integer);
  end;

  { the base constructor reaches this one under a condition only }
  TLaterStore = class(TStore)
  private
    FExtra: Integer;
    FSum: Integer;
  protected
    procedure Later; override;
  public
    constructor Create(ASize, AExtra: Integer);
  end;

implementation

constructor TSectorStore.Create(ASize, AExtra: Integer);
begin
  inherited Create(ASize);
  FExtra := AExtra;
end;

procedure TSectorStore.Load;
begin
  FTotal := Size + FExtra; // HIT
end;

constructor TListStore.Create(ASize: Integer);
begin
  inherited Create(ASize);
  FNames := TStringList.Create;
end;

destructor TListStore.Destroy;
begin
  FNames.Free;
  inherited Destroy;
end;

procedure TListStore.Load;
begin
  inherited Load;
  FNames.Add('x'); // HIT
end;

constructor TTestedStore.Create(ASize: Integer);
begin
  inherited Create(ASize);
  FNames := TStringList.Create;
  FOther := TStringList.Create;
  FReady := True;
end;

procedure TTestedStore.Load;
begin
  if Assigned(FNames) then FNames.Add('x');
  if FOther <> nil then FOther.Add('x');
  if FReady then FSum := 1;
end;

constructor TLeaveStore.Create(ASize, AExtra: Integer);
begin
  inherited Create(ASize);
  FExtra := AExtra;
end;

procedure TLeaveStore.Load;
begin
  if Size = 0 then Exit;
  FSum := Size + FExtra;
end;

constructor TEarlyStore.Create(ASize, AExtra: Integer);
begin
  FExtra := AExtra;
  inherited Create(ASize);
  FExtra := AExtra + 1;
end;

procedure TEarlyStore.Load;
begin
  FSum := Size + FExtra;
end;

constructor TSelfStore.Create(ASize, AExtra: Integer);
begin
  inherited Create(ASize);
  FExtra := AExtra;
  FZero := 0;
end;

procedure TSelfStore.Load;
begin
  FExtra := 1;
  FSum := FZero + FExtra;
end;

constructor TLaterStore.Create(ASize, AExtra: Integer);
begin
  inherited Create(ASize);
  FExtra := AExtra;
end;

procedure TLaterStore.Later;
begin
  FSum := Size + FExtra;
end;

end.
