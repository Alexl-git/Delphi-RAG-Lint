---
rule: destructor-not-nil-safe
units: System.SysUtils, System.Classes
---

# destructor-not-nil-safe

When a constructor raises, Delphi calls the destructor of the half-built object. If the file cannot be opened, FLog is still nil there. Free may be called on nil, any other method may not.

## Wrong

```pascal
type
  TImporter = class
  strict private
    FSource: TFileStream;
    FLog: TStringList;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
  end;

constructor TImporter.Create(const AFileName: string);
begin
  inherited Create;
  FSource := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  FLog := TStringList.Create;
end;

destructor TImporter.Destroy;
begin
  FLog.SaveToFile('import.log', TEncoding.UTF8);
  FLog.Free;
  FSource.Free;
  inherited;
end;
```

## Right

```pascal
type
  TImporter = class
  strict private
    FSource: TFileStream;
    FLog: TStringList;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
  end;

constructor TImporter.Create(const AFileName: string);
begin
  inherited Create;
  FSource := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  FLog := TStringList.Create;
end;

destructor TImporter.Destroy;
begin
  if Assigned(FLog) then
    FLog.SaveToFile('import.log', TEncoding.UTF8);
  FLog.Free;
  FSource.Free;
  inherited;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows. `strict private` came with Delphi 2005. In older versions write `private`.
