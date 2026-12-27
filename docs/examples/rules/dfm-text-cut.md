---
rule: dfm-text-cut
scope: project
library: yes
---

# dfm-text-cut

The label was drawn for a shorter text or a smaller font. Nobody gets an error: the user reads "Delivery ad" and guesses the rest.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object DeliveryLabel: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Delivery address of the customer'
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object DeliveryLabel: TLabel
    Left = 8
    Top = 8
    Width = 200
    Height = 13
    AutoSize = False
    Caption = 'Delivery address of the customer'
  end
end
```
