---
rule: di-per-thread-in-task
scope: project
no-compile: needs Spring4D
---

# di-per-thread-in-task

The threads of a pool are used again and again. Two jobs that run one after the other on the same thread share the connection, with the open transaction the first one left behind.

## Wrong

```pascal
unit Jobs;

interface

type
  IConnection = interface
    ['{3E8A2C57-11F4-4A6E-9B0A-5C2D7E9F1A01}']
    procedure Execute;
  end;

  TConnection = class(TInterfacedObject, IConnection)
  public
    procedure Execute;
  end;

procedure RunJob;

implementation

uses
  System.Threading, Spring.Container;

procedure TConnection.Execute;
begin
  Writeln('done');
end;

procedure RunJob;
begin
  TTask.Run(
    procedure
    begin
      GlobalContainer.Resolve<IConnection>.Execute;
    end).Wait;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Jobs in 'Jobs.pas';

begin
  GlobalContainer.RegisterType<TConnection>.Implements<IConnection>.AsSingletonPerThread;
  GlobalContainer.Build;
  RunJob;
end.
```

## Right

```pascal
unit Jobs;

interface

type
  IConnection = interface
    ['{3E8A2C57-11F4-4A6E-9B0A-5C2D7E9F1A01}']
    procedure Execute;
  end;

  TConnection = class(TInterfacedObject, IConnection)
  public
    procedure Execute;
  end;

procedure RunJob;

implementation

uses
  System.Threading, Spring.Container;

procedure TConnection.Execute;
begin
  Writeln('done');
end;

procedure RunJob;
begin
  TTask.Run(
    procedure
    begin
      GlobalContainer.Resolve<IConnection>.Execute;
    end).Wait;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Jobs in 'Jobs.pas';

begin
  GlobalContainer.RegisterType<TConnection>.Implements<IConnection>.AsTransient;
  GlobalContainer.Build;
  RunJob;
end.
```
