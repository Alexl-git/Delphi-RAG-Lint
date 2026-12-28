# ask: container-map

**The whole Spring4D container of a project on one page.** Every registration (implementation -> interface, with its lifetime), every interface, and every place that resolves it, grouped by the unit that registers or resolves. The interfaces are coloured by what is wrong with them: resolved but registered nowhere, registered with two lifetimes, registered and never resolved. `wiring` answers the same question for ONE interface; this map is project-wide. One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts).

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

```
drag-lint ask container-map --target project --db <project.sqlite>
```

`--cap N` bounds the interfaces drawn (default 40); the interfaces with the most registrations and resolve sites are kept, and the chart says how many were left out. Every interface, drawn or not, is also written as `container_map.csv` (interface, state, registrations, lifetimes, resolve_sites, registered_in, resolved_in) beside the diagram.

## You select

Nothing: project-wide (the target is accepted and ignored; use `project`). Ask the index that holds the container configuration -- a registration made in another project's index is not visible.

## The chart shows

* Left: one box per unit that registers, one row per `RegisterType<TImpl>.Implements<IIntf>` or `RegisterType<IIntf, TImpl>` chain, the lifetime (singleton, transient, ...) dimmed beside it. The tooltip names the routine that holds the registration.
* Middle: one box per interface with its number of registrations and resolves, coloured by its state (the first that applies):
  * red -- **resolved, registered nowhere** (a `Resolve<I>` that fails at run time unless something outside this index registers I);
  * yellow -- **registered only by a call the index could not bind** (`RegisterInstance<I>`, `RegisterType<T>` without `Implements`);
  * orange -- **registered with different lifetimes** (two registrations, one a singleton and one transient, say);
  * grey -- **registered, never resolved here**;
  * green -- registered and resolved, one lifetime.
* Right: one box per unit that resolves, one row per `Resolve<I>` / `TryResolve<I>` site, captioned with the routine that holds it.

Rows and linked interface boxes click through to the source line.

## It stands on

The facts the 1.64 dependency-injection rules (`di-resolve-unregistered`, `di-duplicate-registration`, `di-registration-unreachable`, `di-impl-not-implementing`) read, all in the index since schema 8: `di_bindings` (one row per registration chain), the `di-resolve` references (one per resolve site, with the routine that holds it) and the `di-unresolved` references (registration calls the extractor could not bind; their source text is read to see which interface they name). Names match as the rules match them: case-blind, unit qualifiers dropped (`Unit.IFoo` = `IFoo`).

## Read it carefully

* A `Resolve<I>` where I is a generic type parameter (`TFactory<I>.Make`) is not a service; it is counted under "not drawn" and not coloured red.
* Red is not reachability: the chart does not ask whether the resolving routine is ever called. `lint-all` with `di-resolve-unregistered` does.
* Two registrations of the same interface with ONE lifetime stay green here; `di-duplicate-registration` reports them when both are reachable.