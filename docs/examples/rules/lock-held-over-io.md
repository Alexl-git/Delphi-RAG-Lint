---
rule: lock-held-over-io
scope: project
library: yes
---

# lock-held-over-io

Every thread that asks for the number of prices waits until the file is read. On a slow network drive that takes seconds. Read the file first and hold the lock only for the assignment.

## Wrong

```pascal
unit Prices;

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs;

type
  TPriceList = class
  strict private
    FLock: TCriticalSection;
    FLines: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Load(const AFileName: string);
    function Count: Integer;
  end;

implementation

constructor TPriceList.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FLines := TStringList.Create;
end;

destructor TPriceList.Destroy;
begin
  FLines.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TPriceList.Load(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    FLock.Enter;
    try
      Lines.LoadFromFile(AFileName, TEncoding.UTF8);
      FLines.Assign(Lines);
    finally
      FLock.Leave;
    end;
  finally
    Lines.Free;
  end;
end;

function TPriceList.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FLines.Count;
  finally
    FLock.Leave;
  end;
end;

end.
```

## Right

```pascal
unit Prices;

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs;

type
  TPriceList = class
  strict private
    FLock: TCriticalSection;
    FLines: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Load(const AFileName: string);
    function Count: Integer;
  end;

implementation

constructor TPriceList.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FLines := TStringList.Create;
end;

destructor TPriceList.Destroy;
begin
  FLines.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TPriceList.Load(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    FLock.Enter;
    try
      FLines.Assign(Lines);
    finally
      FLock.Leave;
    end;
  finally
    Lines.Free;
  end;
end;

function TPriceList.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FLines.Count;
  finally
    FLock.Leave;
  end;
end;

end.
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`, and call `LoadFromFile` without the encoding, which came with Delphi 2009.
