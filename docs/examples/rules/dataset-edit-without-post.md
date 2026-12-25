---
rule: dataset-edit-without-post
units: Data.DB, FireDAC.Comp.Client
---

# dataset-edit-without-post

The new value is only in the edit buffer. The next Close or Next throws it away, or saves it, depending on the kind of dataset.

## Wrong

```pascal
procedure RenameCustomer(ATable: TFDTable; const AName: string);
begin
  ATable.Edit;
  ATable.FieldByName('NAME').AsString := AName;
end;
```

## Right

```pascal
procedure RenameCustomer(ATable: TFDTable; const AName: string);
begin
  ATable.Edit;
  ATable.FieldByName('NAME').AsString := AName;
  ATable.Post;
end;
```
