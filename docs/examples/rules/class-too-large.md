---
rule: class-too-large
config: {"thresholds": {"class-too-large": 12}}
---

# class-too-large

A class that loads, checks, prints and mails has four reasons to change, and nobody can keep all of it in mind. The default limit is 1500 lines of method bodies; the example sets it to 12.

## Wrong

```pascal
type
  TOrderManager = class
  public
    procedure Load;
    procedure Print;
    procedure Mail;
  end;

procedure TOrderManager.Load;
begin
  Writeln('open the file');
  Writeln('read the orders');
end;

procedure TOrderManager.Print;
begin
  Writeln('choose the printer');
  Writeln('print the invoice');
end;

procedure TOrderManager.Mail;
begin
  Writeln('connect to the server');
  Writeln('send the invoice');
end;
```

## Right

```pascal
type
  TOrderStore = class
  public
    procedure Load;
  end;

  TOrderPrinter = class
  public
    procedure Print;
  end;

  TOrderMailer = class
  public
    procedure Mail;
  end;

procedure TOrderStore.Load;
begin
  Writeln('open the file');
  Writeln('read the orders');
end;

procedure TOrderPrinter.Print;
begin
  Writeln('choose the printer');
  Writeln('print the invoice');
end;

procedure TOrderMailer.Mail;
begin
  Writeln('connect to the server');
  Writeln('send the invoice');
end;
```
