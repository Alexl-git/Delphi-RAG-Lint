---
rule: kdf-low-iterations
---

# kdf-low-iterations

Every guess of a password costs the attacker these iterations. With a few hundred, billions of guesses are cheap.

## Wrong

```pascal
type
  TdxPBKDF2 = class
    class function DeriveKey(const APassword, ASalt: string; AIterations, ALength: Integer): string; static;
  end;

class function TdxPBKDF2.DeriveKey(const APassword, ASalt: string; AIterations, ALength: Integer): string;
begin
  Result := Copy(APassword + ASalt, AIterations, ALength);
end;

function MakeKey(const APassword, ASalt: string): string;
begin
  Result := TdxPBKDF2.DeriveKey(APassword, ASalt, 1000, 32);
end;
```

## Right

```pascal
const
  ITERATIONS = 600000;

type
  TdxPBKDF2 = class
    class function DeriveKey(const APassword, ASalt: string; AIterations, ALength: Integer): string; static;
  end;

class function TdxPBKDF2.DeriveKey(const APassword, ASalt: string; AIterations, ALength: Integer): string;
begin
  Result := Copy(APassword + ASalt, AIterations, ALength);
end;

function MakeKey(const APassword, ASalt: string): string;
begin
  Result := TdxPBKDF2.DeriveKey(APassword, ASalt, ITERATIONS, 32);
end;
```

## Delphi 5

The directive `static` came with Delphi 2006. In older versions leave it out: a class function works without it.
