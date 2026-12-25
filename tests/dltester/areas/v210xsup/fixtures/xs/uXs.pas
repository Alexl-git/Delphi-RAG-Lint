unit uXs;

interface

type
  IShape = interface
    procedure Draw;
    procedure Erase;
  end;

  TAnc = class
  public
    procedure Hello; virtual;
  end;

  TGold = class(TAnc)
  protected
    FCount: Integer;
    function Calc: Integer; virtual;
  public
    procedure Keep;
    property Count: Integer read FCount;
  end;

  TReader = class
  protected
    FStay: Integer;
  public
    function Peek: Integer;
    property Stay: Integer read FStay;
    procedure Lone;
  end;

  TPriv = class
  private
    FSecret: Integer;
  strict private
    FLocked: Integer;
  public
    procedure Show;
    procedure Spare;
  end;

  TImpl = class(TInterfacedObject, IShape)
  public
    procedure Draw;
    procedure Erase;
    procedure Other;
  end;

  TGen<T> = class
  public
    procedure Run;
  end;

  TSelfRef = class
  public
    function Clone: TSelfRef;
    procedure Plain;
  end;

  TShared = class
  public
    FA, FB: Integer;
    procedure Solo;
  end;

  TOuter = class
  public
    type
      TInner = class
      public
        procedure Deep;
      end;
  end;

  TTwin = class
  public
    procedure Same;
  end;

implementation

procedure TAnc.Hello;
begin
end;

function TGold.Calc: Integer;
begin
  Result := FCount * 2;
end;

procedure TGold.Keep;
begin
  FCount := Calc;
end;

function TReader.Peek: Integer;
begin
  Result := FStay + 1;
end;

procedure TReader.Lone;
begin
  NotIndexedAnywhere;
end;

procedure TPriv.Show;
begin
  FSecret := FLocked;
end;

procedure TPriv.Spare;
begin
end;

procedure TImpl.Draw;
begin
end;

procedure TImpl.Erase;
begin
end;

procedure TImpl.Other;
begin
end;

procedure TGen<T>.Run;
begin
end;

function TSelfRef.Clone: TSelfRef;
begin
  Result := TSelfRef.Create;
end;

procedure TSelfRef.Plain;
begin
end;

procedure TShared.Solo;
begin
end;

procedure TOuter.TInner.Deep;
begin
end;

procedure TTwin.Same;
begin
end;

end.
