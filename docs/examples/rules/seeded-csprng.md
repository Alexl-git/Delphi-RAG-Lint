---
rule: seeded-csprng
---

# seeded-csprng

A constant seed makes the generator produce the same values on every run, so every key or token made from them can be guessed.

## Wrong

```pascal
const
  FIXED_SEED = 12345;

type
  TSecureRandom = class
  private
    FState: Int64;
  public
    procedure SetSeed(ASeed: Int64);
  end;

procedure TSecureRandom.SetSeed(ASeed: Int64);
begin
  FState := ASeed;
end;

procedure Prepare(ARandom: TSecureRandom);
begin
  ARandom.SetSeed(FIXED_SEED);
end;
```

## Right

```pascal
type
  TSecureRandom = class
  private
    FState: Int64;
  public
    procedure SetSeed(ASeed: Int64);
  end;

procedure TSecureRandom.SetSeed(ASeed: Int64);
begin
  FState := ASeed;
end;

procedure Prepare(ARandom: TSecureRandom; AEntropy: Int64);
begin
  ARandom.SetSeed(AEntropy);
end;
```
