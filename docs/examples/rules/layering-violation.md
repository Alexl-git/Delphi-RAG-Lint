---
rule: layering-violation
no-proof: the rule needs the layers to be described in a configuration file
---

# layering-violation

A lower layer that uses a form can no longer be built, tested or reused without the user interface.
The rule needs a file that names the layers and says which may use which: `drag-lint-layers.json` in the folder of the run, or
`--layers <file>`. The wiki page lint-project shows it. Without that file the rule is silent.

## Wrong

```text
unit OrderStore;        // data layer
uses
  OrderForm;            // user interface layer
```

## Right

```text
unit OrderStore;        // data layer
type
  TOrderChanged = procedure(AOrderId: Integer) of object;
// The form assigns the event; the data layer does not know the form.
```
