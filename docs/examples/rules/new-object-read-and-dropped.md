---
rule: new-object-read-and-dropped
scope: project
---

# new-object-read-and-dropped

Every read of Score builds a new object. The points go into an object that nobody keeps: they are lost and the memory leaks. A property that returns an object should return the same one each time.

## Wrong

```pascal
type
  TScore = class
  strict private
    FPoints: Integer;
  public
    property Points: Integer read FPoints write FPoints;
  end;

  TPlayer = class
  strict private
    function GetScore: TScore;
  public
    property Score: TScore read GetScore;
  end;

function TPlayer.GetScore: TScore;
begin
  Result := TScore.Create;
end;

procedure Win(APlayer: TPlayer);
begin
  APlayer.Score.Points := 3;
end;
```

## Right

```pascal
type
  TScore = class
  strict private
    FPoints: Integer;
  public
    property Points: Integer read FPoints write FPoints;
  end;

  TPlayer = class
  strict private
    FScore: TScore;
  public
    constructor Create;
    destructor Destroy; override;
    property Score: TScore read FScore;
  end;

constructor TPlayer.Create;
begin
  inherited Create;
  FScore := TScore.Create;
end;

destructor TPlayer.Destroy;
begin
  FScore.Free;
  inherited;
end;

procedure Win(APlayer: TPlayer);
begin
  APlayer.Score.Points := 3;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
