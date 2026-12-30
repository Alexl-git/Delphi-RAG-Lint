# Effect Summary Legend

The purity analysis writes a short token string for every routine it judges --
`symbol_facts.effect_summary` in the index. It is what `hover --format json`
returns as `effect_summary`, what [`ask effects`](ask-effects) draws token by
token, and what the lint rules `discarded-effect-free-result`,
`query-name-with-effect` and `assert-with-side-effect` read. This page is the
key to it.

## The tokens

| Token | Meaning |
|---|---|
| `g` | Touches state beyond the routine: writes a global or unit-level variable or an element of one, uses an external resource (file system, registry, network, a transaction verb), or runs SQL -- a SQL READ counts too. |
| `h` | Frees heap storage it did not allocate -- `Dispose` / `FreeMem`, directly or through a callee that does. |
| `s` | Writes fields of its own instance (`Self`), directly or through a method of its own that does; a write through a pointer or array held in a field counts. |
| `o` | Writes a variable of the routine it is nested in: a local or a parameter of the enclosing routine, an element or field of one, or its `Result`. The enclosing routine itself can still be effect-free, because the variable is its own. (Since 2.8; an older build reads `o` as `?`.) |
| `p<k>` | Writes through parameter `k`: a `var`/`out` parameter, a field of an object passed in, or the memory a pointer, dynamic array or untyped parameter gives access to (`P^:=`, `P[i]:=`, `(P + n)^:=`, `TRec(Buf).X:=`), also when the write goes through a local that was assigned from the parameter. Stepping a by-value pointer (`Inc(P)`) is no write. `k` is **0-based**, counted over the routine's declared parameters (`p0` is the first). One token per parameter. |
| `?` | Something could not be bound or classified -- an unresolved callee, a receiver the analysis could not place, a capped parameter list, a write whose target could not be followed, an `asm` block (assembler is not analysed), a `raise` in the routine itself (without the call the exception does not come), an array subscript on an object whose default property is not in the index, a name nobody resolved that may be a call, or a stored token this build does not recognise. `?` is an ADMISSION, not an effect: it means "not proven", never "has an effect". |

Tokens are comma-joined in a fixed order -- `g`, `h`, `s`, `o`, then each `p<k>`
in ascending `k`, then `?` -- so `g,p0,p3,?` is a routine that writes global
state, writes through its first and fourth parameters, and also calls
something the analysis could not see into. Readers ignore blanks around a
token and its case.

## Empty is not the same as NULL

| Stored value | `effect_free` | Means |
|---|---|---|
| `''` (empty string) | `1` | **Proven effect-free.** Nothing to name. Hover and the `document` block show this as **Effect-free (proven)**. |
| one or more tokens | `0` | Not proven effect-free; the tokens say why. `effect_witness` names the FIRST blocker in words, e.g. `writes through parameter #1 (AReason)` -- the `#k` there uses the same 0-based numbering as `p<k>`. |
| NULL | NULL | **Not analysed.** The `purity` resolve stage has not run on this index yet, or the routine's file was re-indexed since. Absence of a verdict is ignorance, never a clean bill. |

A symbol that is not a routine with a body (a type, a field, a declaration
without an implementation) has no `symbol_facts` row at all.

## What is judged by name, and what is not

`Insert`, `Delete`, `Copy`, `Round` and the other compiler intrinsics are known by
name only in a bare call or behind `System.`. `FItems.Insert(0, S)` is a method: it is
followed through the project index or the library index, and is `?` when neither has it.
The same holds for a bare `Delete(0)` in a class whose ancestor is outside the index.
A class operator (`A + B` on a record), the getter behind `X[I]` and every overload the
resolver could not tell apart count as called. A class operator of a library record adds
what the library index knows of it; an operator the library index has not proved adds `?`
only when the library was indexed with `--deep`. (Since 2.9.)

An element of an array of functions, read without brackets (`X:= F[1]`), is a call: `?`.
Two names of the same memory (`L: PByte absolute N`) are one: what is assigned to `L` is in
`N`, so a write through `N^` is a write through the parameter given to `L`. (Since 2.9.)

A function that keeps its answers in a dictionary of its own object (it looks the key up,
returns what it finds, and on a miss stores the answer it returns under the same key) is
`?` with the witness `fills FMap (possibly a cache)` or that of the lookup, not `s`, and so
are its callers. It is never called effect-free: the comparer of a dictionary is virtual. A
counter, a `seen before` set and a fill under another key keep `s`. The lookup is
`TryGetValue(K, V)`, or `ContainsKey(K)` when the function answers `FMap[K]`. A
`TStringList` used that way is `?` for `Add` and `AddObject`, which are virtual;
`FList.Values[K]:= V` and `FList.Objects[I]:= X` stay `s`. (Since 2.9.)

`BoolToStr(B, True)`, `StrToBool` and `TryStrToBool` put the default words into the public
lists `TrueBoolStrs` and `FalseBoolStrs` when these are empty. That is `?`, not `g`, for
them and for their callers, and never effect-free. `BoolToStr(B)` has no effect. The library
index has to be built with 2.9 as well. (Since 2.9.)

`TStringBuilder.Append` and `AppendLine` change the builder and nothing else when every
argument is a text, a character or a number by its declared type. An object (its `ToString`
is virtual), a Boolean, a record, or a name whose type is not known keeps `?`. A builder the
routine makes with `TStringBuilder.Create`, never copies and never passes on is its own
storage: such a routine can be effect-free. A builder that came in as a parameter gives
`p<k>`, one in a field gives `s`. (Since 2.9; needs a library index.)

Opening a file stream with `fmOpenRead` written at the call is a read (`?`), not `g`; so is
`TFile.ReadAllText`. A mode that stands in a variable, and `fmCreate`, keep `g`. (Since 2.9.)

## Where each reader sees it

* **Hover** -- the text card prints only **Effect-free (proven)**, and only for a
  proven routine; the JSON form (`hover --format json`) carries `effect_free`,
  `effect_summary` and `effect_witness` for every analysed routine. See
  [Hover at Cursor](Hover-at-Cursor).
* **`document` / autodoc block** -- carries the same **Effect-free (proven)**
  marker and nothing otherwise; the tokens are not written into source.
* **`ask effects`** -- charts the tokens, naming each `p<k>` from the signature.
* **SQL** -- `drag-lint sql --db <db> --query "SELECT ... FROM symbol_facts"`;
  the column contract is in `docs/INDEX-SCHEMA.md`, section 2.15.

The source of truth is `TEffectSummary.Encode` / `Decode` in
`src/analysis/DRagLint.Analysis.Purity.pas`; if this page and that code ever
disagree, the code wins and this page is the bug.

## Who uses the effect of a routine

Some rules and one refactoring depend on what a call changes. They all get the same answer: yes, no or not known.

* **A method of an object that the routine holds** counts as a change when that method changes its object.
  A cache fill, the fill of an object made on first use and a call in the arguments of a `raise` stay excused, as in the stored summary.
* **A virtual method or a method of an interface** counts as a change only when every implementation in the index
  changes something. If only some do, or none is in the index, the answer is not known. It is never "no": another
  program can add an implementation.
* **A constructor that the routine calls** does not make the routine count as one that changes something: an object is
  often made on first use only. The answer is then not known.
* **A lock that the routine takes and gives back** (`BeginRead` and `EndRead` on the same object) is no change.
* **A value that is filled in on first use** is no change for a rule: the second read answers as the first did. For
  a refactoring it is one.

| Where | What it does with the answer |
|---|---|
| `repeated-else-if-condition`, `duplicate-logical-operand`, `contradictory-condition` | Say nothing when the condition changes something, because the second read can answer differently. When it is not known, the message says so. |
| `manual-min-max`, `manual-inrange` | Say nothing when a value they would read once instead of twice changes something, or when the `if` assigns a property whose setter does: `Max` would run the setter each time. |
| `side-effect-in-short-circuit`, `assert-with-side-effect` | Report a virtual or interface method when every implementation in the index changes something. |
| `query-name-with-effect` | Reports a change made through an object the routine holds, also behind a virtual method. |
| [change-signature](change-signature) | Drops or moves an argument only when it is proved that nothing is lost. |

What is not seen: a class operator of a record, and a condition whose value another condition between the two changes.
