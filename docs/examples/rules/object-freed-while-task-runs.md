---
rule: object-freed-while-task-runs
also: exception-escapes-thread
units: System.SysUtils, System.Classes, System.Threading
scope: project
---

# object-freed-while-task-runs

The task runs later, on another thread. By then the routine that started it has already freed the list, so the task works with an object that no longer exists. Wait for the task before you free what it uses.

## Wrong

```pascal
procedure ExportNames;
var
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Names.Add('Anna');
    TTask.Run(
      procedure
      begin
        Names.SaveToFile('names.txt', TEncoding.UTF8);
      end);
  finally
    Names.Free;
  end;
end;
```

## Right

```pascal
procedure ExportNames;
var
  Names: TStringList;
  Task: ITask;
begin
  Names := TStringList.Create;
  try
    Names.Add('Anna');
    Task := TTask.Run(
      procedure
      begin
        Names.SaveToFile('names.txt', TEncoding.UTF8);
      end);
    // more work here, at the same time
    Task.Wait;
  finally
    Names.Free;
  end;
end;
```

## Delphi 5

TTask came with Delphi XE7 and anonymous methods with Delphi 2009. In older versions put the work into a class that descends from TThread; it creates and frees the object in its Execute.
