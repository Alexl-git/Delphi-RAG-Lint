---
rule: class-passed-as-interface
scope: project
---

# class-passed-as-interface

A const parameter does not count the reference. The new object has a count of 0: it is never freed, or already freed after the first use inside. A variable of the interface type counts correctly.

## Wrong

```pascal
type
  IJob = interface
    ['{D2A4B6C8-1E3F-4A5B-8C7D-9E0F1A2B3C01}']
    procedure Execute;
  end;

  TJob = class(TInterfacedObject, IJob)
  public
    procedure Execute;
  end;

procedure TJob.Execute;
begin
  Writeln('done');
end;

procedure Run(const AJob: IJob);
begin
  AJob.Execute;
end;

procedure RunOnce;
begin
  Run(TJob.Create);
end;
```

## Right

```pascal
type
  IJob = interface
    ['{D2A4B6C8-1E3F-4A5B-8C7D-9E0F1A2B3C01}']
    procedure Execute;
  end;

  TJob = class(TInterfacedObject, IJob)
  public
    procedure Execute;
  end;

procedure TJob.Execute;
begin
  Writeln('done');
end;

procedure Run(const AJob: IJob);
begin
  AJob.Execute;
end;

procedure RunOnce;
var
  Job: IJob;
begin
  Job := TJob.Create;
  Run(Job);
end;
```
