# Spring4D container rules (dependency-injection, project-wide)

Four lint rules over the Spring4D container facts of a project index (1.64, lane D1, PLAN-RULES-165 rows B1-B4). They read what `index` already stores -- `di_bindings` (fluent `RegisterType<T>.Implements<I>` chains), the `di-resolve` / `di-unresolved` references, the call graph and the type heritage -- so they need no re-parse. All four are project-wide (`lint-all`), category `dependency-injection`, ON by default.

## Running the rules
```
drag-lint lint-all --db <project.sqlite>
drag-lint lint-all --db <project.sqlite> --rule di-registration-unreachable
```
Switch one off with `"disabled": ["di-duplicate-registration"]` in `drag-lint-lint.json`, or accept one site with a `dl:ok <rule>` review on the reported line.

## Reachability
Three of the rules ask whether a routine ever runs. A routine is **reached** when a resolved call or a reference to its name leads, through any chain of callers, to code outside every routine (the program body, an `initialization` section, a DFM event binding, a declaration), or to a routine the framework calls by itself: `virtual`, `override`, `dynamic`, `abstract`, `message`, `published`, or named like a method of an interface. A by-name reference counts even when it is not a call (`P := RegisterAll;`), so a method pointer keeps its target reached. A walk that visits more than 400 routines answers "reached".

Without a program (`.dpr`) in the index the closure is not whole -- the caller and the registration may live in the application that uses the units -- so `di-resolve-unregistered` and `di-registration-unreachable` stay silent and every routine counts as reached.

## di-resolve-unregistered (warning)
A `Resolve<I>` that the program reaches, for an `I` that no registration in the project names: no `RegisterType<T>.Implements<I>` / `.As<I>`, no `RegisterInstance<I>` / `RegisterFactory<I>` (any registration the index stores as `di-unresolved` counts for every type it names), and no self-registered class (`RegisterType<TFoo>` without `Implements`) implementing `I`. Spring4D raises when the line runs.

Not reported: `TryResolve` (it answers False by design); a resolve of a generic parameter of the enclosing routine or class (`Resolve<I>`, `Resolve<IDataService<I>>` inside `TObjectFactory<I>` -- a wildcard); a resolve in a routine nothing reaches (the ORM3 `TPlanFactory` overloads); a project that holds no registration at all (the container is configured outside it). Type texts compare without whitespace, case or unit qualifiers (`DIIntf.IAlpha` = `IAlpha`).

## di-duplicate-registration (warning)
The same interface (and the same registration name -- `Implements<I>('a')` and `Implements<I>('b')` are different) registered twice by code that runs. ONE finding per pair of registering routines, however many interfaces they share; it sits on the later registration of the pair's first shared interface and names the earlier one and the count. A routine that registers the same interface twice is a pair with itself.

Not reported: a registration marked `.AsDefault` (the deliberate override); a registration in a routine nothing reaches -- that whole routine is `di-registration-unreachable` instead (the ORM3 SERVER shape: 265 interfaces registered in two units, one of them dead, gives 0 duplicates and 1 unreachable).

## di-registration-unreachable (warning)
A routine that holds container registrations (fluent or not, including ones inside an anonymous method passed to a helper such as `SafeRegister`) and that nothing reaches: a dead container configuration whose registrations never run. Reported once per routine, on its implementation header, with the number of registrations. A routine called only from other unreached routines is unreached too.

Not reported: registrations in an `initialization` section or the program body; a routine reached through a method pointer, an override or a published method.

## di-impl-not-implementing (error)
`RegisterType<TFoo>.Implements<IBar>` where neither `TFoo` nor any ancestor implements `IBar`; Spring4D raises `ERegistrationException` when the container is built. Interface inheritance counts (`TFoo` implementing `IChild = interface(IBar)` is accepted), and a generic interface matches by its base name.

Not reported: `IBar` not declared in the index (a library interface), `TFoo` not in the index or generic, or a heritage that passes through a class the index does not hold (other than the RTL roots `TObject`, `TInterfacedObject`, `TComponent` and friends, which cannot implement a project interface). This rule does not ask whether the registration runs.

## Fixtures
`tests\fixtures\v164\di-project\` (`main`, `noreg`, `nodpr`), runner `tests\autotest\run_v164_di_project.ps1`: every `// FIRE <rule>` line must report and every other line stay silent.
## Spring4D AST rules (1.64, lane D2)

Three more `dependency-injection` rules that read one parse tree (no index fact):

* `di-resolve-in-loop` (hint, ON): a `Resolve` call inside a loop body.
* `di-service-locator` (hint, OFF): a `Resolve` call outside the composition root (service-locator use).
* `di-registration-error-swallowed` (warning, ON): a registration inside a `try ... except` whose handler
  swallows the exception. One finding per swallowing helper routine, not one per call site. Same-unit
  helpers only.

```
drag-lint lint <file.pas> --rule di-resolve-in-loop
```

## di-captive-dependency (warning, 1.65, lane D3a)
A singleton registration (`RegisterType<TFoo>.Implements<IFoo>.AsSingleton`) whose implementation is injected with an interface that is registered only `transient` (the default) or `AsSingletonPerThread`. The container builds that dependency once, and the singleton keeps it for the life of the program; a per-thread one is then used from every thread that reaches the singleton. One finding per singleton registration, at the registration line, naming every captured member.

What counts as injected (what Spring4D would inject):
* the constructor marked `[Inject]`; without one, the greediest constructor (most parameters of a registered type) of the nearest class in the heritage chain that declares a constructor;
* every `[Inject]` field or property along the indexed heritage chain.

Not reported: a `TFunc<IFoo>`, `Lazy<IFoo>` or `ILazy<IFoo>` parameter (resolved on demand, the fix this rule suggests); a dependency of the same or a longer lifetime; an interface that is also registered as a singleton anywhere (a named one included); pooled and custom lifetimes (`AsPooled`, `AsCustom`); a transient or per-thread captor; a field without `[Inject]`; an implementation class not in the index, generic, or declared twice. Like `di-impl-not-implementing`, the rule does not ask whether the registration runs.

```
drag-lint lint-all --db <project.sqlite> --rule di-captive-dependency
```
Fixture `tests\fixtures\v165\di-captive\main`, runner `tests\autotest\run_v165_di_captive.ps1`.
