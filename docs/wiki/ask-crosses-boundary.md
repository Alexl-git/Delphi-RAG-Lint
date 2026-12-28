# ask: crosses-boundary

**Does this routine's work leave the process.** One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts) for the model, the bundle and click-to-source.

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

From RAD Studio: *drag-lint > Reports > Does this routine leave the process...* -- put the caret on the selection first (see [IDE Menu Reference](IDE-Menu-Reference#reports)).

From a terminal, ask it by name:

```
drag-lint ask crosses-boundary --target MyClient.Orders.TOrderClient.SendOrder --db <project.sqlite>
```

## You select

A method or routine.

## The chart shows

A verdict -- CROSSES (with the protocol commands and transport calls that carry it), IS THE BOUNDARY (the routine is the transport), SPEAKS TO THE DATABASE ITSELF (since 2.11), or NO EVIDENCE -- plus the evidence rows. Given the other tier's index as a counterpart, the far side of each command is named.

## A program without a server (2.11)

A program that opens its own database connection has no pipe or broadcast unit. Then the answer says so
(`no transport unit in this program`) and lists the calls to the database that the routine makes, also those of the routines
it calls, up to eight levels deep: `qryOrders.ApplyUpdates in TfrmOrders.SaveOrder @uOrders.pas:48`. One index is enough.

## It stands on

Enum-value binding for the commands a routine speaks, plus call edges to the transport.

## Parameters

Optional counterpart index (the other half of a client/server system). Without it the chart shows one side and says so.

## Read it carefully

The verdict is a judgement made FROM the evidence, so the evidence count is always in the header beside it.
