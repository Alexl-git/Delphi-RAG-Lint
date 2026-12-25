---
rule: di-duplicate-registration
scope: project
no-compile: needs Spring4D
---

# di-duplicate-registration

Which of the two classes do you get? It depends on the order of the calls, and the order changes when somebody sorts the units. Give the second one a name, or delete it.

## Wrong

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

## Right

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
