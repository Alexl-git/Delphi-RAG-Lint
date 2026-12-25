# fixed-array-counter-unchecked (IDXEVID24, 2.4)

A fixed-size array (`array [0 .. 100] of Integer`) has a capacity the code chose once. An append
into it through a counter that nobody tests against that capacity works until the input grows: the
101st port line, the 501st reading, the 52nd record of a dataset walk. With `{$R+}` that is an
`ERangeError` in front of a user; with `{$R-}` it is a silent overwrite of whatever lies behind the
array. This rule reports those appends by POSITIVE evidence, not by a failed proof.

Default **OFF** since 2.8 (11 of 20 findings were right: the others end by the arithmetic of the loop or by a test after the step), category `bug-patterns`, severity `warning`, no autofix (where the capacity test goes --
skip, `Break`, raise, grow the array -- is a design decision). Run only it with
`drag-lint lint <file> --rule fixed-array-counter-unchecked`.

## What it reports

One finding, at the ACCESS, when all of these hold:

1. the array is declared `array [Lo .. Hi] of` in this unit (field, local or unit variable; the bounds
   are literals or constants);
2. the index is a plain local of the routine;
3. there is evidence:
   - **E1 step counter**: the index is set to a constant before a loop that encloses the access and
     steps it (`Inc(i)`, `Inc(i, k)`, `i := i + k`), and every write of it inside that loop is a step;
   - **E2 count copy**: the write that reaches the access is `i := V`, and this file steps `V`
     somewhere (`Inc(V)`, `V := V + 1`) -- `V` is a count;
4. no test of the index (E1) or of the index and `V` (E2) on the path: no `<`, `<=`, `>`, `>=`, `<>`,
   `InRange` / `EnsureRange` in a condition around the access, between the write and the access, or
   anywhere in the stepping loop;
5. the declared type of the index (or of `V`) is not a subrange inside `Lo .. Hi`.

```pascal
Count:= 0;
while FLines.Count > 0 do
begin
  FChannels[Count]:= StrToIntDef(FLines[0], 0);   // reported: FChannels is array [0 .. 100]
  FLines.Delete(0);
  Inc(Count);
end;

I:= FSampleCount;                                 // FSampleCount is stepped elsewhere in the unit
if not FSamples[I].Filled then Dec(I);            // reported: FSamples[0] when the list is empty
```

## What stays silent

- a capacity test before the access (`if N <= High(A) then`, `if N >= Length(A) then Break`);
- a loop condition that bounds the counter (`while (N <= High(A)) and ...`);
- an index compared with anything on the path (`while (I <= FCount) and ...`): the class-invariant
  shape -- left to the OFF sweep `index-possibly-out-of-range`;
- dynamic arrays, strings and lists; another unit's array;
- a `for` counter; a parameter index (the caller's contract);
- a counter typed as a subrange of the array's range (`N: 0 .. 100` on `array [0 .. 100]`);
- a count copy behind a non-empty test (`if FCount > 0 then begin I:= FCount; A[I] ... end`).

## The fix

Test the counter against the array before the access, and decide what happens when it is full:

```pascal
if Count > High(FChannels) then
  Break;                                          // or raise, or log and skip
FChannels[Count]:= PNum;
Inc(Count);
```

## Why it is ON and the sweep OFF

`index-possibly-out-of-range` reports every access it cannot PROVE in range. On four corpora (the
product itself and three customer code bases) it gave 562 findings, of which a judged sample of 61 held
5 real overruns. All five were the shapes above. From 2.4 the sweep is OFF by default
(`--enable index-possibly-out-of-range` for an audit) and this rule is the ON view. When both run, the
sweep does not report an access this rule already reported.

Design: `tests\dltester\areas\v240idxevid24\DESIGN.md`. Tests: DLTester area `v240idxevid24`
(`DLT.V240idxevid24.Evidence`), lint fixture `tests\lint\fixed-array-counter-unchecked.pas`.

See also: [[index-possibly-out-of-range]], [[constant-index-out-of-range]].
