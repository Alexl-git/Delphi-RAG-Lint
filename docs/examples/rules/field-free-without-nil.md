---
rule: field-free-without-nil
units: System.SysUtils, System.Classes
---

# field-free-without-nil

After Close the object lives on, and its field still points to the freed stream. The destructor frees it a second time.

## Wrong

```pascal
type
  TRecorder = class
  strict private
    FStream: TStream;
  public
    destructor Destroy; override;
    procedure Close;
  end;

procedure TRecorder.Close;
begin
  FStream.Free;
end;

destructor TRecorder.Destroy;
begin
  FStream.Free;
  inherited;
end;
```

## Right

```pascal
type
  TRecorder = class
  strict private
    FStream: TStream;
  public
    destructor Destroy; override;
    procedure Close;
  end;

procedure TRecorder.Close;
begin
  FreeAndNil(FStream);
end;

destructor TRecorder.Destroy;
begin
  FStream.Free;
  inherited;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
