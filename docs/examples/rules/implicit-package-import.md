---
rule: implicit-package-import
no-proof: the example is a package file, which the test cannot write
---

# implicit-package-import

The compiler takes a unit that the package does not list into it silently. Two packages that do the same cannot be loaded together.

## Wrong

```pascal
package Ex_implicit_package_import;

requires
  rtl;

contains
  Invoices in 'Invoices.pas';

end.
```

```pascal
unit Invoices;

interface

implementation

uses
  Totals;

end.
```

```pascal
unit Totals;

interface

implementation

end.
```

## Right

```pascal
package Ex_implicit_package_import;

requires
  rtl;

contains
  Invoices in 'Invoices.pas',
  Totals in 'Totals.pas';

end.
```

```pascal
unit Invoices;

interface

implementation

uses
  Totals;

end.
```

```pascal
unit Totals;

interface

implementation

end.
```
