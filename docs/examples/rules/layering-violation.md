---
rule: layering-violation
no-proof: the rule needs the layers to be described in a configuration file
---

# layering-violation

A lower layer that uses a form can no longer be built, tested or reused without the user interface.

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
