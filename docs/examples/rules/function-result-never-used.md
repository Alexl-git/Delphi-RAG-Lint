---
rule: function-result-never-used
scope: project
library: yes
---

# function-result-never-used

CopyOrders returns False when the copy failed, but no call in the program looks at that. The day is closed without a backup and nobody hears of it. The finding stands once at the function and names the calls.

## Wrong

```pascal
unit Backup;

interface

procedure CloseDay(const AFolder: string);

implementation

uses
  System.SysUtils;

function CopyOrders(const AFolder: string): Boolean;
begin
  Result := RenameFile('Orders.new', AFolder + '\Orders.bak');
end;

procedure CloseDay(const AFolder: string);
begin
  CopyOrders(AFolder);
end;

end.
```

## Right

```pascal
unit Backup;

interface

procedure CloseDay(const AFolder: string);

implementation

uses
  System.SysUtils;

type
  EBackupFailed = class(Exception);

function CopyOrders(const AFolder: string): Boolean;
begin
  Result := RenameFile('Orders.new', AFolder + '\Orders.bak');
end;

procedure CloseDay(const AFolder: string);
begin
  if not CopyOrders(AFolder) then
    raise EBackupFailed.Create('The orders were not copied');
end;

end.
```
