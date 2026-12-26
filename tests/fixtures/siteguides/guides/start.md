# Getting started

The store keeps its orders in [[Store.Orders.TOrderList]]; add one with
[[Store.Orders.TOrderList.Add(string; Integer)]] or [[Store.Orders.TOrderList.Add()|the short form]].
The quokka of the warehouse packs with [[Store.Orders.TOrderList.PackOldest]].

```pascal region:Store.Orders.Open the store
```

Then read [how to pack](packing.md#by-hand), or [[guide:admin/backup]].
