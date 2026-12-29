unit DLT.CR.ForinElementBind;

/// <summary>`for var X in A` and `var X := A[i]` / `Y as T` / `F(x)` type X as the collection's element
/// type when the declaration proves it (RECV-UNDECIDABLE slice, 1.43); every N case is a trap that binds a
/// WRONG method if the proof is dropped.</summary>
/// <remarks>Twin of tests\callresolve\run_forin_element_bind.ps1. The old runner holds ONE Check per
/// helper line (4 lines: V, Binds, TextOnly, Declines) that executes 115 times; this twin makes one
/// test per executed check (115 tests: the index check plus one TestCase per marker, same
/// expectations). The embedded fixture sources were extracted verbatim to
/// tests\callresolve\fixtures\forin-elem. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_forin_element_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrForinElementBindTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    FDbBuilt: Boolean;
    function UnitOf(const pMarker: string): string;
    function LineOf(const pMarker: string): Integer;
    function CallAt(const pMarker, pName: string): TArray<TArray<string>>;

  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>The call at the marker binds the named target (one row, edge target equal).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name at that line.</param>
    /// <param name="pTarget">Expected qualified name of the edge target.</param>
    [Test]
    [TestCase('C1 the written-type control', 'C1,Bar,uDefs.TFoo.Bar')]
    [TestCase('F1 local TArray<T>', 'F1,Bar,uDefs.TFoo.Bar')]
    [TestCase('F2 open array parameter', 'F2,Bar,uDefs.TFoo.Bar')]
    [TestCase('F3 parameter, begin..end body', 'F3,Bar,uDefs.TFoo.Bar')]
    [TestCase('F4 alias of TArray<T>', 'F4,Bar,uDefs.TFoo.Bar')]
    [TestCase('F4B alias of an alias', 'F4B,Bar,uDefs.TFoo.Bar')]
    [TestCase('F4C alias of array of T', 'F4C,Bar,uDefs.TFoo.Bar')]
    [TestCase('F5 static array', 'F5,Bar,uDefs.TFoo.Bar')]
    [TestCase('F5B alias of a static array', 'F5B,Bar,uDefs.TFoo.Bar')]
    [TestCase('F6 own field', 'F6,Bar,uDefs.TFoo.Bar')]
    [TestCase('F7 inherited field', 'F7,Bar,uDefs.TFoo.Bar')]
    [TestCase('F8 the one visible unit var', 'F8,Bar,uDefs.TFoo.Bar')]
    [TestCase('F8B the NF12 var from a plain routine: NF12 is not a dead var', 'F8B,Bar,uDefs.TFoo.Bar')]
    [TestCase('F9 TArray<TArray<T>>: the inner loop reads the outer''s type', 'F9,Bar,uDefs.TFoo.Bar')]
    [TestCase('F12 a chain through the element type', 'F12,Ping,uDefs.TInner.Ping')]
    [TestCase('F13 an outer routine''s local', 'F13,Bar,uDefs.TFoo.Bar')]
    [TestCase('F14 own non-indexed property', 'F14,Bar,uDefs.TFoo.Bar')]
    [TestCase('F15 sibling loops, each its own X', 'F15,Bar,uDefs.TFoo.Bar')]
    [TestCase('F15B', 'F15B,Ping,uDefs.TInner.Ping')]
    [TestCase('NF10', 'NF10,Bar,uAmb2.TAmb.Bar')]
    [TestCase('I1 a local', 'I1,Bar,uDefs.TFoo.Bar')]
    [TestCase('I1B a subscript holding a call and a comma inside its parens', 'I1B,Bar,uDefs.TFoo.Bar')]
    [TestCase('I2 a field', 'I2,Bar,uDefs.TFoo.Bar')]
    [TestCase('I3 an open array parameter', 'I3,Bar,uDefs.TFoo.Bar')]
    [TestCase('I4 an alias, then a chain', 'I4,Ping,uDefs.TInner.Ping')]
    [TestCase('I5 a static array', 'I5,Bar,uDefs.TFoo.Bar')]
    [TestCase('I6 the one visible unit var', 'I6,Bar,uDefs.TFoo.Bar')]
    [TestCase('I7 X is itself an array: a for-in over it reads on', 'I7,Bar,uDefs.TFoo.Bar')]
    [TestCase('NI9 two subscript groups (1.70: the chain is typed)', 'NI9,Bar,uDefs.TFoo.Bar')]
    [TestCase('NI5 two subscripts in one group (2.0: one subscript per dimension)', 'NI5,Bar,uDefs.TFoo.Bar')]
    [TestCase('L1 TList<T>', 'L1,Bar,uDefs.TFoo.Bar')]
    [TestCase('L2 TObjectList<T>', 'L2,Bar,uDefs.TFoo.Bar')]
    [TestCase('L3 Spring''s IList<T>', 'L3,Bar,uDefs.TFoo.Bar')]
    [TestCase('L4 TList<TList<T>>: the inner loop reads the outer''s type', 'L4,Bar,uDefs.TFoo.Bar')]
    [TestCase('L5 an alias of TList<T>', 'L5,Bar,uDefs.TFoo.Bar')]
    [TestCase('L6 L[i] over TList<T>', 'L6,Bar,uDefs.TFoo.Bar')]
    [TestCase('L7 OL[i] over TObjectList<T>', 'L7,Bar,uDefs.TFoo.Bar')]
    [TestCase('L8 IL[i] over IList<T>', 'L8,Bar,uDefs.TFoo.Bar')]
    [TestCase('L9 a field', 'L9,Bar,uDefs.TFoo.Bar')]
    [TestCase('NL4 D[''a''] over TDictionary<K,TFoo> gives the VALUE type (1.52 9de010441, ValueElementTypeText)', 'NL4,Bar,uDefs.TFoo.Bar')]
    [TestCase('A1 an identifier', 'A1,Bar,uDefs.TFoo.Bar')]
    [TestCase('A2 a call with a comma in its arguments', 'A2,Bar,uDefs.TFoo.Bar')]
    [TestCase('A3 a parenthesised value, a unit-qualified type', 'A3,Bar,uDefs.TFoo.Bar')]
    [TestCase('A4 a subscripted value', 'A4,Bar,uDefs.TFoo.Bar')]
    [TestCase('NA5', 'NA5,Bar,uAmb2.TAmb.Bar')]
    [TestCase('R1 var U := F(x), then for-in over U', 'R1,Bar,uDefs.TFoo.Bar')]
    [TestCase('R2 var U := OwnMethod(x)', 'R2,Bar,uDefs.TFoo.Bar')]
    [TestCase('R2B for-in over OwnMethod(x)', 'R2B,Bar,uDefs.TFoo.Bar')]
    [TestCase('R3 var U := A.B(x)', 'R3,Bar,uDefs.TFoo.Bar')]
    [TestCase('R4 for-in over F(x)', 'R4,Bar,uDefs.TFoo.Bar')]
    [TestCase('R5 for-in over A.B(x)', 'R5,Bar,uDefs.TFoo.Bar')]
    [TestCase('R6 a TList<T> result', 'R6,Bar,uDefs.TFoo.Bar')]
    [TestCase('R6B and its subscript', 'R6B,Bar,uDefs.TFoo.Bar')]
    [TestCase('R7 a result of an alias type', 'R7,Bar,uDefs.TFoo.Bar')]
    [TestCase('R8 for-in over A.Field', 'R8,Bar,uDefs.TFoo.Bar')]
    [TestCase('R9 for-in over A.Property', 'R9,Bar,uDefs.TFoo.Bar')]
    [TestCase('R10 var U := A.Field', 'R10,Bar,uDefs.TFoo.Bar')]
    [TestCase('R11 for-in over A.ListField', 'R11,Bar,uDefs.TFoo.Bar')]
    { 2.3 INT23C: NF16B was a decline until XRES23J typed `for var X in [A, B]` from same-typed elements. D is a
      TFoo (a class, not an ordinal), so [D, D] is an array constructor, not a set; dcc64 37.0 compiles
      `for var X in [D, D] do X.Bar` with X: TFoo, so the bind to uDefs.TFoo.Bar is right (marker name kept). }
    [TestCase('NF16B an array constructor of same-typed elements types X (2.3 XRES23J)', 'NF16B,Bar,uDefs.TFoo.Bar')]
    procedure Binds(const pMarker, pName, pTarget: string);
    /// <summary>No edge, receiver type text kept as written (an element type outside the project).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name at that line.</param>
    /// <param name="pText">Expected receiver_type_text.</param>
    [Test]
    [TestCase('F10 an element type outside the project', 'F10,Foo,string')]
    [TestCase('F11 an element type outside the project', 'F11,Add,TNotHere')]
    [TestCase('I8 an element type outside the project', 'I8,Foo,string')]
    [TestCase('I9 an element type outside the project', 'I9,Add,TNotHere')]
    [TestCase('R12 an element type outside the project', 'R12,Foo,string')]
    [TestCase('NF14 a method of the class shadows the unit var: its own element type, which has no Bar', 'NF14,Bar,TInner')]
    [TestCase('NI1 an indexed property: its signature IS the element, an array without a Bar (1.70)', 'NI1,Bar,TArray')]
    [TestCase('NI4 a member after the subscript: TInner, which has no Bar (1.70)', 'NI4,Bar,TInner')]
    [TestCase('NF7 array of const: the element is a TVarRec, which has no such member', 'NF7,Bar,TVarRec')]
    [TestCase('NF19 a string enumerates its characters', 'NF19,Bar,Char')]
    [TestCase('NI2 a string subscript is a character', 'NI2,Bar,Char')]
    procedure TextOnly(const pMarker, pName, pText: string);
    /// <summary>The call stays unbound: no edge and no receiver type text (a wrong receiver is worse than none).</summary>
    /// <param name="pMarker">Marker comment of the fixture line.</param>
    /// <param name="pName">Call name at that line.</param>
    [Test]
    [TestCase('NF1 TArray<T> of the class''s generic T (uUse.T exists)', 'NF1,Bar')]
    [TestCase('NF2 TArray<K> of the method''s generic K (uUse.K exists)', 'NF2,Bar')]
    [TestCase('NF3 FItems: TArray<T> inherited from TBox<TFoo>, substitution not modelled', 'NF3,Bar')]
    [TestCase('NF4 a generic class, not an array', 'NF4,Bar')]
    [TestCase('NF5 array of array: the element is no plain type name', 'NF5,Bar')]
    [TestCase('NF6 a multi-dimensional array', 'NF6,Bar')]
    [TestCase('NF8 a with target declares the collection''s name', 'NF8,Bar')]
    [TestCase('NF9 a self reference, which must also terminate', 'NF9,Bar')]
    [TestCase('NF11 the element name means another type at the loop than at the alias', 'NF11,Bar')]
    [TestCase('NF12 a library ancestor may declare the name', 'NF12,Bar')]
    [TestCase('NF13 a local const shadows the unit var', 'NF13,Bar')]
    [TestCase('NF15 a used unit declares a routine of the name', 'NF15,Bar')]
    [TestCase('NF16 for var I := 0 to n is no for-in', 'NF16,Bar')]
    [TestCase('NF16C a selector is not a bare identifier', 'NF16C,Bar')]
    [TestCase('NF17 an untyped collection local', 'NF17,Bar')]
    [TestCase('NI3 a default property of a generic class', 'NI3,Bar')]
    [TestCase('NI6 the element is itself array of T', 'NI6,Bar')]
    [TestCase('NI7 a dereference after the subscript', 'NI7,Bar')]
    [TestCase('NI8 an operator after the subscript', 'NI8,Bar')]
    [TestCase('NI10 a self reference', 'NI10,Bar')]
    [TestCase('NL1 a project type of a library list''s name', 'NL1,Bar')]
    [TestCase('NL2 a dictionary enumerates pairs', 'NL2,Bar')]
    [TestCase('NL3 a queue is not modelled', 'NL3,Bar')]
    [TestCase('NL5 TList<T> in a unit that does not use the library unit', 'NL5,Bar')]
    [TestCase('NL6 TList<T> of the class''s generic T (uGen.T exists)', 'NL6,Bar')]
    [TestCase('NL7 TList<T> inherited from TGenBox<TFoo>, substitution not modelled', 'NL7,Bar')]
    [TestCase('NA1 an operator before the cast: `as` binds to its right operand only', 'NA1,Bar')]
    [TestCase('NA2 two casts', 'NA2,Bar')]
    [TestCase('NA3 a member after the parenthesised cast', 'NA3,Bar')]
    [TestCase('NA4 a cast to the class''s generic T (uGen.T exists)', 'NA4,Bar')]
    [TestCase('NA6 `is` is no cast', 'NA6,Bar')]
    [TestCase('NA7 a `not` before the cast', 'NA7,Bar')]
    [TestCase('NR1 an overloaded routine: the other overload is another element', 'NR1,Bar')]
    [TestCase('NR2 TArray<T> of a generic class, substitution not modelled', 'NR2,Bar')]
    [TestCase('NR2B a bare call to the same, inside the generic class (uGen.T exists)', 'NR2B,Bar')]
    [TestCase('NR3 inherited from TGenBox<TFoo>, bare', 'NR3,Bar')]
    [TestCase('NR3B inherited from TGenBox<TFoo>, through a receiver', 'NR3B,Bar')]
    [TestCase('NR3C a field inherited from TGenBox<TFoo>, through a receiver', 'NR3C,Bar')]
    [TestCase('NR4 two visible routines of the name', 'NR4,Bar')]
    [TestCase('NR5 the element name means another type at the local than at the routine', 'NR5,Bar')]
    [TestCase('NR5B the same, read directly', 'NR5B,Bar')]
    [TestCase('NR6 a parameter of the name called as a value', 'NR6,Bar')]
    [TestCase('NR7 a with target declares the routine''s name', 'NR7,Bar')]
    [TestCase('NR8 a library ancestor may declare the routine''s name', 'NR8,Bar')]
    procedure Declines(const pMarker, pName: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrForinElementBindTest.UnitOf(const pMarker: string): string;
begin
  Result:= if TRegEx.IsMatch(pMarker, '^(L\d|NL\d|A\d|NA\d|R\d|NR\d)') then 'uGen' else 'uUse';
  if pMarker = 'NL5' then
    Result:= 'uNoGen';
end;

function TDLCrForinElementBindTest.LineOf(const pMarker: string): Integer;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FSrc, UnitOf(pMarker) + '.pas'));
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '// ' + TRegEx.Escape(pMarker) + '$') then
      Exit(I + 1);
  raise EInvalidOpException.Create('no marker ' + pMarker);
end;

function TDLCrForinElementBindTest.CallAt(const pMarker, pName: string): TArray<TArray<string>>;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.receiver_type_text AS rtt, (SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE ce.ref_id = r.id) AS tq FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(LineOf(pMarker)) +
    ' AND f.path LIKE ''%\' + UnitOf(pMarker) + '.pas''');
  Result:= nil;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + [[R.Cell(I, 'tq'), R.Cell(I, 'rtt')]];
end;

procedure TDLCrForinElementBindTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('forinelem');
  FSrc:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(FSrc);
  for var F: string in TDirectory.GetFiles(TCR.Fixture('forin-elem')) do
    TDLWorkDir.CopyInto(F, FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FSrc, 'App.dpr'), '--db', FDb], FWork);
  FDbBuilt:= TFile.Exists(FDb);
end;

procedure TDLCrForinElementBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrForinElementBindTest.IndexBuilt;
begin
  Assert.IsTrue(FDbBuilt, FDb);
end;

procedure TDLCrForinElementBindTest.Binds(const pMarker, pName, pTarget: string);
begin
  var R: TArray<TArray<string>>:= CallAt(pMarker, pName);
  Assert.IsTrue((Length(R) = 1) and (R[0][0] = pTarget),
    pMarker + ' ' + pName + ' binds ' + pTarget + ': rows=' + IntToStr(Length(R)) + (if Length(R) > 0 then ' tq=' + R[0][0] + ' rtt=' + R[0][1] else ''));
end;

procedure TDLCrForinElementBindTest.TextOnly(const pMarker, pName, pText: string);
begin
  var R: TArray<TArray<string>>:= CallAt(pMarker, pName);
  Assert.IsTrue((Length(R) = 1) and (R[0][0] = '') and (R[0][1] = pText),
    pMarker + ' ' + pName + ': no edge, type text ' + pText + ': rows=' + IntToStr(Length(R)) + (if Length(R) > 0 then ' tq=' + R[0][0] + ' rtt=' + R[0][1] else ''));
end;

procedure TDLCrForinElementBindTest.Declines(const pMarker, pName: string);
begin
  var R: TArray<TArray<string>>:= CallAt(pMarker, pName);
  Assert.IsTrue((Length(R) = 1) and (R[0][0] = '') and (R[0][1] = ''),
    pMarker + ' ' + pName + ' stays unbound: rows=' + IntToStr(Length(R)) + (if Length(R) > 0 then ' tq=' + R[0][0] + ' rtt=' + R[0][1] else ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrForinElementBindTest);

end.
