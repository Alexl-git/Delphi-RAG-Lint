---
rule: ancestor-not-in-project
scope: project
wrong-no-compile: the unit with the ancestor is missing, which is the mistake
no-proof: the rule needs the index of the Delphi library, to know that the ancestor is not there either
---

# ancestor-not-in-project

The program compiles on your machine, because the unit lies in some folder of your search path. On the next machine, and on the build server, it does not. Add the unit to the project.

## Wrong

```pascal
unit OrderForms;

interface

uses
  BaseForms;

type
  TOrderForm = class(TBaseForm)
  end;

implementation

end.
```

## Right

```pascal
unit BaseForms;

interface

uses
  Vcl.Forms;

type
  TBaseForm = class(TForm)
  end;

implementation

end.
```

```pascal
unit OrderForms;

interface

uses
  BaseForms;

type
  TOrderForm = class(TBaseForm)
  end;

implementation

end.
```
