---
rule: sent-not-handled
no-proof: the rule compares two programs and needs the index of both
---

# sent-not-handled

The client sends a command that the server does not know. The server ignores it or closes the connection, and the order is not deleted.

## Wrong

```pascal Shop.Client.pas
unit Shop.Client;

interface

uses
  Pipes.Commands;

procedure DeleteOrder(AID: Integer);

implementation

procedure DeleteOrder(AID: Integer);
begin
  SendCommand(scDelete, AID);
end;

end.
```

```pascal Pipes.Commands.pas
unit Pipes.Commands;

interface

type
  TShopCommand = (scLoad, scDelete);

procedure SendCommand(ACommand: TShopCommand; AID: Integer);
procedure HandleCommand(ACommand: TShopCommand; AID: Integer);

implementation

procedure SendCommand(ACommand: TShopCommand; AID: Integer);
begin
  Writeln(Ord(ACommand), ' ', AID);
end;

procedure HandleCommand(ACommand: TShopCommand; AID: Integer);
begin
  if ACommand = scLoad then
    Writeln('load ', AID);
end;

end.
```

## Right

```pascal Shop.Client.pas
unit Shop.Client;

interface

uses
  Pipes.Commands;

procedure DeleteOrder(AID: Integer);

implementation

procedure DeleteOrder(AID: Integer);
begin
  SendCommand(scDelete, AID);
end;

end.
```

```pascal Pipes.Commands.pas
unit Pipes.Commands;

interface

type
  TShopCommand = (scLoad, scDelete);

procedure SendCommand(ACommand: TShopCommand; AID: Integer);
procedure HandleCommand(ACommand: TShopCommand; AID: Integer);

implementation

procedure SendCommand(ACommand: TShopCommand; AID: Integer);
begin
  Writeln(Ord(ACommand), ' ', AID);
end;

procedure HandleCommand(ACommand: TShopCommand; AID: Integer);
begin
  case ACommand of
    scLoad: Writeln('load ', AID);
    scDelete: Writeln('delete ', AID);
  end;
end;

end.
```
