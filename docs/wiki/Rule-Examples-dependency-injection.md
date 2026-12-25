# Rule examples: dependency injection

All groups: [Rule examples](Rule-Examples).

## di-build-missing

The project registers types with a Spring4D container and no call to the container's Build exists anywhere in it (a Build resolved to a class that is no container does not count): the registrations are never completed. One finding, on the first registration. Silent without a program or without a registration in the index; a Build in a package outside the index is not seen. Project-wide

Without Build the container knows the types but never connects them. The first Resolve raises an exception, often only on the way the tests do not take.

Default: ON, warning.

**Wrong**

```pascal
unit Services;

interface

type
  IClock = interface
    ['{5B0E7A52-6B6C-4E4C-9A53-0B9B6C0C7F10}']
    function Hour: Integer;
  end;

  TClock = class(TInterfacedObject, IClock)
  public
    function Hour: Integer;
  end;

implementation

function TClock.Hour: Integer;
begin
  Result := 9;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  Writeln(GlobalContainer.Resolve<IClock>.Hour);
end.
```

**Right**

```pascal
unit Services;

interface

type
  IClock = interface
    ['{5B0E7A52-6B6C-4E4C-9A53-0B9B6C0C7F10}']
    function Hour: Integer;
  end;

  TClock = class(TInterfacedObject, IClock)
  public
    function Hour: Integer;
  end;

implementation

function TClock.Hour: Integer;
begin
  Result := 9;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.Build;
  Writeln(GlobalContainer.Resolve<IClock>.Hour);
end.
```

## di-captive-dependency

A Spring4D singleton registration whose implementation is injected (the \[Inject] or else the greediest constructor of the nearest class that declares one, or an \[Inject] field / property) with an interface registered only transient or singleton-per-thread: the dependency is captured for the life of the program and, per-thread, used from every thread. TFunc\<I> / Lazy\<I> parameters, pooled or custom lifetimes and an interface also registered as a singleton are not reported. Project-wide

The cache lives as long as the program, and it keeps the first connection for ever. A connection that was meant to be new for every use is now shared, and after a network error it never comes back.

Default: ON, warning.

**Wrong**

```pascal
unit Services;

interface

type
  IConnection = interface
    ['{0D9B9A41-7C0F-4B53-8B2C-1D8D9E6B5A01}']
  end;

  ICache = interface
    ['{0D9B9A41-7C0F-4B53-8B2C-1D8D9E6B5A02}']
  end;

  TConnection = class(TInterfacedObject, IConnection)
  end;

  TCache = class(TInterfacedObject, ICache)
  strict private
    FConnection: IConnection;
  public
    constructor Create(const AConnection: IConnection);
    property Connection: IConnection read FConnection;
  end;

implementation

constructor TCache.Create(const AConnection: IConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TConnection>.Implements<IConnection>;
  GlobalContainer.RegisterType<TCache>.Implements<ICache>.AsSingleton;
  GlobalContainer.Build;
end.
```

**Right**

```pascal
unit Services;

interface

uses
  System.SysUtils;

type
  IConnection = interface
    ['{0D9B9A41-7C0F-4B53-8B2C-1D8D9E6B5A01}']
  end;

  ICache = interface
    ['{0D9B9A41-7C0F-4B53-8B2C-1D8D9E6B5A02}']
  end;

  TConnection = class(TInterfacedObject, IConnection)
  end;

  // asks for a new connection whenever it needs one
  TCache = class(TInterfacedObject, ICache)
  strict private
    FNewConnection: TFunc<IConnection>;
  public
    constructor Create(const ANewConnection: TFunc<IConnection>);
    property NewConnection: TFunc<IConnection> read FNewConnection;
  end;

implementation

constructor TCache.Create(const ANewConnection: TFunc<IConnection>);
begin
  inherited Create;
  FNewConnection := ANewConnection;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TConnection>.Implements<IConnection>;
  GlobalContainer.RegisterType<TCache>.Implements<ICache>.AsSingleton;
  GlobalContainer.Build;
end.
```

## di-duplicate-registration

One interface (and registration name) registered twice by reachable code: one finding per pair of registering routines, at the later registration. A registration marked AsDefault and one in a routine nothing reaches (di-registration-unreachable) do not count. Project-wide

Which of the two classes do you get? It depends on the order of the calls, and the order changes when somebody sorts the units. Give the second one a name, or delete it.

Default: ON, warning.

**Wrong**

```pascal
unit Services;

interface

procedure RegisterMail;
procedure RegisterTestMail;

implementation

uses
  Spring.Container;

type
  IMailer = interface
    ['{2F4C5F0A-93B8-4C35-9D62-6C1B0F4F2C11}']
  end;

  TSmtpMailer = class(TInterfacedObject, IMailer)
  end;

  TFileMailer = class(TInterfacedObject, IMailer)
  end;

procedure RegisterMail;
begin
  GlobalContainer.RegisterType<TSmtpMailer>.Implements<IMailer>;
end;

procedure RegisterTestMail;
begin
  GlobalContainer.RegisterType<TFileMailer>.Implements<IMailer>;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  RegisterMail;
  RegisterTestMail;
  GlobalContainer.Build;
end.
```

**Right**

```pascal
unit Services;

interface

procedure RegisterMail;
procedure RegisterTestMail;

implementation

uses
  Spring.Container;

type
  IMailer = interface
    ['{2F4C5F0A-93B8-4C35-9D62-6C1B0F4F2C11}']
  end;

  TSmtpMailer = class(TInterfacedObject, IMailer)
  end;

  TFileMailer = class(TInterfacedObject, IMailer)
  end;

procedure RegisterMail;
begin
  GlobalContainer.RegisterType<TSmtpMailer>.Implements<IMailer>;
end;

procedure RegisterTestMail;
begin
  GlobalContainer.RegisterType<TFileMailer>.Implements<IMailer>('file');
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  RegisterMail;
  RegisterTestMail;
  GlobalContainer.Build;
end.
```

## di-impl-not-implementing

RegisterType\<TFoo>.Implements\<IBar> where neither TFoo nor any ancestor implements IBar (interface inheritance counts): Spring4D raises ERegistrationException when the container is built. Silent when IBar or TFoo is not in the index or the heritage passes through a class the index does not hold. Project-wide

The compiler cannot check this line, because both types are only parameters. The program compiles and stops at the start, when the container is built.

Default: ON, error.

**Wrong**

```pascal
unit Printers;

interface

type
  IPrinter = interface
    ['{7D1D0C3E-59E1-4E1C-8F0E-0E5A3C1B7701}']
  end;

  TPdfPrinter = class(TInterfacedObject)
  end;

implementation

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Printers in 'Printers.pas';

begin
  GlobalContainer.RegisterType<TPdfPrinter>.Implements<IPrinter>;
  GlobalContainer.Build;
end.
```

**Right**

```pascal
unit Printers;

interface

type
  IPrinter = interface
    ['{7D1D0C3E-59E1-4E1C-8F0E-0E5A3C1B7701}']
  end;

  TPdfPrinter = class(TInterfacedObject, IPrinter)
  end;

implementation

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Printers in 'Printers.pas';

begin
  GlobalContainer.RegisterType<TPdfPrinter>.Implements<IPrinter>;
  GlobalContainer.Build;
end.
```

## di-per-thread-in-task

A Spring4D Resolve\<I> inside the anonymous routine passed to TTask.Run / TTask.Future / TThread.CreateAnonymousThread / TParallel.For / QueueWorkItem, for an interface registered singleton-per-thread: pool threads are reused, so the instance is shared by every task that ran on the thread. A closure handed to TThread.Queue / Synchronize inside it runs on the main thread and is not reported. Project-wide

The threads of a pool are used again and again. Two jobs that run one after the other on the same thread share the connection, with the open transaction the first one left behind.

Default: ON, warning.

**Wrong**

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

**Right**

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

## di-register-after-build

A Register...\<T> call on a container after that container's Build in the same routine (receiver text compared without case, source order; not across routines, not in different branches of one if..else): the container is already built, so the registration is lost or raises

Build closes the list. What is registered afterwards is not connected, and Resolve raises an exception for a type that is plainly there in the source.

Default: ON, warning. The code uses `Spring.Container`.

**Wrong**

```pascal
type
  IClock = interface
    ['{4C6F1B2A-0D3E-4F5A-8B6C-7D8E9F0A1B01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{4C6F1B2A-0D3E-4F5A-8B6C-7D8E9F0A1B02}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterServices;
begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.Build;
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
end;
```

**Right**

```pascal
type
  IClock = interface
    ['{4C6F1B2A-0D3E-4F5A-8B6C-7D8E9F0A1B01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{4C6F1B2A-0D3E-4F5A-8B6C-7D8E9F0A1B02}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterServices;
begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
  GlobalContainer.Build;
end;
```

## di-registered-never-resolved

An interface registered with the container that nothing resolves, nothing injects (constructor parameter, \[Inject] member) and no RegisterInstance / factory span names. Silent when any Resolve uses a generic type parameter (it can resolve anything), without a program or without a registration in the index. OFF by default: container-wide dead-registration noise. Project-wide

Nobody asks for this service any more. The registration keeps the class in the program and makes the reader believe that it is in use.

Default: OFF, hint.

**Wrong**

```pascal
unit Services;

interface

type
  IClock = interface
    ['{F1A2B3C4-D5E6-4F70-8A9B-1C2D3E4F5A01}']
    function Hour: Integer;
  end;

  TClock = class(TInterfacedObject, IClock)
  public
    function Hour: Integer;
  end;

  IFax = interface
    ['{F1A2B3C4-D5E6-4F70-8A9B-1C2D3E4F5A02}']
  end;

  TFax = class(TInterfacedObject, IFax)
  end;

implementation

function TClock.Hour: Integer;
begin
  Result := 9;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.RegisterType<TFax>.Implements<IFax>;
  GlobalContainer.Build;
  Writeln(GlobalContainer.Resolve<IClock>.Hour);
end.
```

**Right**

```pascal
unit Services;

interface

type
  IClock = interface
    ['{F1A2B3C4-D5E6-4F70-8A9B-1C2D3E4F5A01}']
    function Hour: Integer;
  end;

  TClock = class(TInterfacedObject, IClock)
  public
    function Hour: Integer;
  end;

implementation

function TClock.Hour: Integer;
begin
  Result := 9;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.Build;
  Writeln(GlobalContainer.Resolve<IClock>.Hour);
end.
```

## di-registration-error-swallowed

A container registration inside a try..except that swallows (one finding per registration), or inside a closure given to a routine that swallows (SafeRegister: ONE finding on the helper, not per call site): duplicate or broken registrations are lost silently

A registration fails only when the program is wrong. The error is thrown away here, and the user gets a different one an hour later, in another place. Let the program stop at the start.

Default: ON, warning. The code uses `System.SysUtils, Spring.Container`.

**Wrong**

```pascal
type
  ILog = interface
    ['{8A5B3C1D-2E4F-4A6B-9C7D-1E2F3A4B5C01}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterServices;
begin
  try
    GlobalContainer.RegisterType<TLog>.Implements<ILog>;
  except
    on E: Exception do ;
  end;
end;
```

**Right**

```pascal
type
  ILog = interface
    ['{8A5B3C1D-2E4F-4A6B-9C7D-1E2F3A4B5C01}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterServices;
begin
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
end;
```

## di-registration-unreachable

A routine holding Spring4D container registrations that nothing reaches: no resolved or by-name caller chain leads to the program body, an initialization section, an event binding or a virtual, published or interface method -- a dead container configuration whose registrations never run. Only the root of a dead chain is reported (the routine nothing calls); routines reached only from it are counted in its finding. Project-wide; silent without a program in the index

The registration stands in the source, so everybody believes that it is in force. Nobody calls the routine.

Default: ON, warning.

**Wrong**

```pascal
unit Services;

interface

type
  IClock = interface
    ['{6E7F8A9B-1C2D-4E3F-8A4B-5C6D7E8F9A01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{6E7F8A9B-1C2D-4E3F-8A4B-5C6D7E8F9A02}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterClock;
procedure RegisterLog;

implementation

uses
  Spring.Container;

procedure RegisterClock;
begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
end;

procedure RegisterLog;
begin
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  RegisterClock;
  GlobalContainer.Build;
end.
```

**Right**

```pascal
unit Services;

interface

type
  IClock = interface
    ['{6E7F8A9B-1C2D-4E3F-8A4B-5C6D7E8F9A01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{6E7F8A9B-1C2D-4E3F-8A4B-5C6D7E8F9A02}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterClock;
procedure RegisterLog;

implementation

uses
  Spring.Container;

procedure RegisterClock;
begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
end;

procedure RegisterLog;
begin
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  RegisterClock;
  RegisterLog;
  GlobalContainer.Build;
end.
```

## di-resolve-in-hot-handler

A Spring4D Resolve\<I> inside a handler that runs for every row or paint: a procedure named like OnCalcFields / OnGetText / OnDrawCell / OnCustomDrawCell / OnTimer / Paint, or bound to one of those events in the form's .dfm. The lookup repeats on every call: resolve once and keep the instance. Project-wide

Paint runs many times a second while the user moves a window. Each time the container looks for the service again, and the picture stutters. Ask once, in the constructor.

Default: ON, hint. The code uses `System.Classes, Vcl.Controls, Spring.Container`.

**Wrong**

```pascal
type
  ITheme = interface
    ['{9B8A7C6D-5E4F-4A3B-8C2D-1E0F9A8B7C01}']
    function BackColor: Integer;
  end;

  TPanelView = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TPanelView.Paint;
begin
  Canvas.Brush.Color := GlobalContainer.Resolve<ITheme>.BackColor;
  Canvas.FillRect(ClientRect);
end;
```

**Right**

```pascal
type
  ITheme = interface
    ['{9B8A7C6D-5E4F-4A3B-8C2D-1E0F9A8B7C01}']
    function BackColor: Integer;
  end;

  TPanelView = class(TCustomControl)
  strict private
    FTheme: ITheme;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

constructor TPanelView.Create(AOwner: TComponent);
begin
  inherited;
  FTheme := GlobalContainer.Resolve<ITheme>;
end;

procedure TPanelView.Paint;
begin
  Canvas.Brush.Color := FTheme.BackColor;
  Canvas.FillRect(ClientRect);
end;
```

## di-resolve-in-loop

Resolve\<I> of the container runs on every iteration of a for / while / repeat loop: resolve once before the loop and reuse the instance

The answer is the same in every round, but the container searches each time; for a transient service it even makes a new object per line.

Default: ON, hint. The code uses `System.Classes, Spring.Container`.

**Wrong**

```pascal
type
  ILog = interface
    ['{1F2E3D4C-5B6A-4798-8A9B-0C1D2E3F4A01}']
    procedure Write(const AText: string);
  end;

procedure LogAll(ALines: TStrings);
var
  Line: string;
begin
  for Line in ALines do
    GlobalContainer.Resolve<ILog>.Write(Line);
end;
```

**Right**

```pascal
type
  ILog = interface
    ['{1F2E3D4C-5B6A-4798-8A9B-0C1D2E3F4A01}']
    procedure Write(const AText: string);
  end;

procedure LogAll(ALines: TStrings);
var
  Line: string;
  Log: ILog;
begin
  Log := GlobalContainer.Resolve<ILog>;
  for Line in ALines do
    Log.Write(Line);
end;
```

## di-resolve-unregistered

A Spring4D Resolve\<I> reachable from the program, in any expression position (assigned, an if-condition, an argument), for an interface that no registration in the project names (RegisterType..Implements, RegisterInstance, RegisterFactory, or a self-registered class implementing it). Generic parameters of the enclosing routine or class are wildcards; TryResolve and resolves in routines nothing reaches are skipped. Project-wide; silent without a program or without any registration in the index

The registration was forgotten or deleted. The compiler has nothing to say about it, and the user gets the exception when he clicks the button.

Default: ON, warning.

**Wrong**

```pascal
unit Services;

interface

type
  IClock = interface
    ['{A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C02}']
    procedure Write(const AText: string);
  end;

  TLog = class(TInterfacedObject, ILog)
  public
    procedure Write(const AText: string);
  end;

implementation

procedure TLog.Write(const AText: string);
begin
  Writeln(AText);
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.Build;
  GlobalContainer.Resolve<ILog>.Write('started');
end.
```

**Right**

```pascal
unit Services;

interface

type
  IClock = interface
    ['{A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C02}']
    procedure Write(const AText: string);
  end;

  TLog = class(TInterfacedObject, ILog)
  public
    procedure Write(const AText: string);
  end;

implementation

procedure TLog.Write(const AText: string);
begin
  Writeln(AText);
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
  GlobalContainer.Build;
  GlobalContainer.Resolve<ILog>.Write('started');
end.
```

## di-service-locator

Resolve\<I> in a unit that holds no registration: the unit is not a composition root, so this is service-locator use; take the dependency by constructor. Not reported: a Resolve on a parameter of the routine (a factory handed the container), one assigned to a unit-level variable (the unit's lazy global accessor), one in ServiceCreate / ServiceStart / ServiceExecute of a class(TService). OFF by default

The constructor says that the class needs nothing, and the first call fails because the container does not know the log. When the constructor asks for it, everybody sees it, and a test can hand over its own log.

Default: OFF, hint.

**Wrong**

```pascal
unit Orders;

interface

type
  ILog = interface
    ['{B7C8D9E0-F1A2-4B3C-8D4E-5F6A7B8C9D01}']
    procedure Write(const AText: string);
  end;

  TOrders = class
  public
    procedure Save;
  end;

implementation

uses
  Spring.Container;

procedure TOrders.Save;
begin
  GlobalContainer.Resolve<ILog>.Write('saved');
end;

end.
```

**Right**

```pascal
unit Orders;

interface

type
  ILog = interface
    ['{B7C8D9E0-F1A2-4B3C-8D4E-5F6A7B8C9D01}']
    procedure Write(const AText: string);
  end;

  TOrders = class
  strict private
    FLog: ILog;
  public
    constructor Create(const ALog: ILog);
    procedure Save;
  end;

implementation

constructor TOrders.Create(const ALog: ILog);
begin
  inherited Create;
  FLog := ALog;
end;

procedure TOrders.Save;
begin
  FLog.Write('saved');
end;

end.
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
