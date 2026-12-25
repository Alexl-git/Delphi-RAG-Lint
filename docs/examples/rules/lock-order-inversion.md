---
rule: lock-order-inversion
units: System.SyncObjs
scope: project
---

# lock-order-inversion

One thread holds the first lock and waits for the second, another the other way round. Both wait forever, rarely and only under load.

## Wrong

```pascal
type
  TBank = class
  private
    FAccounts, FJournal: TCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Book;
    procedure Report;
  end;

constructor TBank.Create;
begin
  inherited Create;
  FAccounts := TCriticalSection.Create;
  FJournal := TCriticalSection.Create;
end;

destructor TBank.Destroy;
begin
  FJournal.Free;
  FAccounts.Free;
  inherited;
end;

procedure TBank.Book;
begin
  FAccounts.Enter;
  try
    FJournal.Enter;
    try
      Writeln('book');
    finally
      FJournal.Leave;
    end;
  finally
    FAccounts.Leave;
  end;
end;

procedure TBank.Report;
begin
  FJournal.Enter;
  try
    FAccounts.Enter;
    try
      Writeln('report');
    finally
      FAccounts.Leave;
    end;
  finally
    FJournal.Leave;
  end;
end;
```

## Right

```pascal
type
  TBank = class
  private
    FAccounts, FJournal: TCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Book;
    procedure Report;
  end;

constructor TBank.Create;
begin
  inherited Create;
  FAccounts := TCriticalSection.Create;
  FJournal := TCriticalSection.Create;
end;

destructor TBank.Destroy;
begin
  FJournal.Free;
  FAccounts.Free;
  inherited;
end;

procedure TBank.Book;
begin
  FAccounts.Enter;
  try
    FJournal.Enter;
    try
      Writeln('book');
    finally
      FJournal.Leave;
    end;
  finally
    FAccounts.Leave;
  end;
end;

procedure TBank.Report;
begin
  FAccounts.Enter;
  try
    FJournal.Enter;
    try
      Writeln('report');
    finally
      FJournal.Leave;
    end;
  finally
    FAccounts.Leave;
  end;
end;
```
