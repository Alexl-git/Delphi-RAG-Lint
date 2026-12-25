---
rule: fixed-cipher-iv
---

# fixed-cipher-iv

With a constant initialisation vector the same text always encrypts to the same bytes. An observer sees which messages are equal and can attack their common beginning.

## Wrong

```pascal
type
  TCipher = class
  public
    procedure Init(const AKey: array of Byte; ABits: Integer; const AIV: string); virtual; abstract;
  end;

procedure StartEncryption(ACipher: TCipher; const AKey: array of Byte);
begin
  ACipher.Init(AKey, 256, 'abcdefgh12345678');
end;
```

## Right

```pascal
type
  TCipher = class
  public
    procedure Init(const AKey: array of Byte; ABits: Integer; const AIV: string); virtual; abstract;
  end;

procedure StartEncryption(ACipher: TCipher; const AKey: array of Byte; const AFreshIV: string);
begin
  ACipher.Init(AKey, 256, AFreshIV);
end;
```
