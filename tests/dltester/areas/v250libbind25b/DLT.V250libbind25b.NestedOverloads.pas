unit DLT.V250libbind25b.NestedOverloads;

/// <summary>2.5 row LIBBIND25-B: since ANCESTORFIELD25 an ARGUMENT is typed by the nested types of the class it is
/// written in, while the overload narrowing still read the PARAMETER types at unit level. With two classes that each
/// nest a TLabelKind the parameter stayed unresolved, the right overload was thrown out and 19 calls of the platform
/// library (FMX.AddressBook.Types, System.Net.Mime, dxRichEdit.Options, dxPDFDocumentViewer) lost their
/// target.</summary>
/// <remarks>Fixture tests\fixtures\v250libbind25b (compiles with dcc64). RED on the 2.5 tip 7741bd374: every test
/// but the controls. Controls: C1 an argument of a DESCENDANT type matches no overload exactly and stays ambiguous
/// without a target; C2 the string overload beside the enum one. T2: before ANCESTORFIELD25 both calls were bound to
/// the unit-level overload, a wrong target. Category v250libbind25b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Overloads told apart by a nested parameter type (2.5 row LIBBIND25-B).</summary>
  [TestFixture]
  [Category('v250libbind25b')]
  TDLV250libbind25bNestedOverloadsTest = class
  strict private
    FWork: string;
    FDb: string;
    function Target(const pUnit, pCall, pName: string): string;
    procedure CheckTarget(const pCall, pExpected: string);
  public
    /// <summary>Indexes tests\fixtures\v250libbind25b into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1 FMX.AddressBook.Types: `TPhone.Create(AKind, ANumber)` and the same for TMail, each with its own
    /// nested TLabelKind.</summary>
    [Test] procedure S1ConstructorByNestedEnum;
    /// <summary>S2 System.Net.Mime: `Keep(Item)`, a nested record against a string; here the record and the overloads
    /// are inherited from another unit.</summary>
    [Test] procedure S2NestedRecordAgainstString;
    /// <summary>S3 dxPDFDocumentViewer: an out parameter of a nested class, called bare and through a field.</summary>
    [Test] procedure S3OutParameterOfNestedClass;
    /// <summary>S4 dxRichEdit.Options: `Actions(AArgs.Actions)`, the parameter `TArgs.TActions` is a nested alias of a
    /// unit-level set type.</summary>
    [Test] procedure S4QualifiedNestedAlias;
    /// <summary>T1 the argument as a local, a field, a property, a typed constant, a bare function and a member of
    /// another object: all bind the enum overload.</summary>
    [Test] procedure T1EveryArgumentForm;
    /// <summary>T2 three overloads whose parameter types are all named TLabelKind (TPhone's, TMail's, the unit
    /// level's): each argument binds its own.</summary>
    [Test] procedure T2SameLeafNameDifferentTypes;
    /// <summary>T3 a Byte argument: an enum never takes it, Integer does.</summary>
    [Test] procedure T3NumberSkipsNestedEnum;
    /// <summary>T4 a class parameter against TObject: the exact type wins.</summary>
    [Test] procedure T4NestedClassAgainstObject;
    /// <summary>T5 K: TBox&lt;string&gt;.TKeys: the type nested in a generic instance, not the generic type itself (which
    /// has a method of the same name: the 2.5 tip and 2.4.0 bound that wrong one).</summary>
    [Test] procedure T5NestedTypeOfGenericInstance;
    /// <summary>T6 a for-in: MoveNext of the enumerator class nested in the iterated class, with a second class nesting
    /// a TEnumerator (the shape of every System.Generics.Collections loop).</summary>
    [Test] procedure T6ForInNestedEnumerator;
    /// <summary>C1 an argument of a descendant class: no exact overload, the call stays ambiguous, no target.</summary>
    [Test] procedure C1DescendantStaysAmbiguous;
    /// <summary>C2 a string argument keeps the string overload.</summary>
    [Test] procedure C2StringOverloadUnchanged;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  UNIT_USE    = 'LbUse.pas';
  UNIT_GEN    = 'LbGen.pas';
  PUT_KIND    = 'certain LbUse.TMail.Put (AKind: TLabelKind)';
  FIND_NODE   = 'certain LbUse.TMail.Find (AIndex: Integer; out ANode: TNode): Boolean';
  TAKE_PHONE  = 'certain LbUse.TPicker.Take (AKind: TPhone.TLabelKind)';
  TAKE_MAIL   = 'certain LbUse.TPicker.Take (AKind: TMail.TLabelKind)';
  TAKE_UNIT   = 'certain LbUse.TPicker.Take (AKind: TLabelKind)';
  NO_TARGET   = 'ambiguous -';

{ `<confidence> <qualified name> <signature>` of the target of the one call of pName in the statement pCall, written once
  in pUnit ('-' without a target). }
function TDLV250libbind25bNestedOverloadsTest.Target(const pUnit, pCall, pName: string): string;
var
  Lines: TStringList;
begin
  var Line: Integer:= 0;
  Lines:= TStringList.Create;
  try
    Lines.LoadFromFile(TDLPaths.Repo('tests\fixtures\v250libbind25b\' + pUnit), TEncoding.ASCII);
    for var I: Integer:= 0 to Lines.Count - 1 do
      if SameText(Trim(Lines[I]), pCall) then
      begin
        Assert.AreEqual(0, Line, 'the statement is written once: ' + pCall);
        Line:= I + 1;
      end;
  finally
    Lines.Free;
  end;
  Assert.IsTrue(Line > 0, 'not in the fixture: ' + pCall);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT c.confidence || '' '' || COALESCE(s.qualified_name || '' '' || s.signature, ''-'') AS q FROM call_edges c JOIN refs r ON r.id=c.ref_id ' +
    'JOIN files f ON f.id=r.file_id LEFT JOIN symbols s ON s.id=r.symbol_id ' +
    'WHERE f.path LIKE ''%\' + pUnit + ''' AND r.name_text=''' + pName + ''' AND r.start_line=' + IntToStr(Line));  // dl:ok sql-like-leading-wildcard@3df7 -- REVIEWED 2026-12-24 LIBBIND25-B: a scratch fixture DB of three files; the stored path is absolute, only its tail is known
  Assert.AreEqual(1, R.RowCount, 'one call edge for ' + pCall);
  Result:= R.Cell(0, 'q');
end;

procedure TDLV250libbind25bNestedOverloadsTest.CheckTarget(const pCall, pExpected: string);
begin
  var Head: string:= Copy(pCall, 1, Pos('(', pCall) - 1);
  Assert.AreEqual(pExpected, Target(UNIT_USE, pCall, Copy(Head, Head.LastIndexOf('.') + 2, MaxInt)), pCall);
end;

procedure TDLV250libbind25bNestedOverloadsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v250libbind25b');
  FDb:= FWork + '\v250libbind25b.sqlite';
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v250libbind25b'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV250libbind25bNestedOverloadsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV250libbind25bNestedOverloadsTest.S1ConstructorByNestedEnum;
begin
  CheckTarget('Result := TPhone.Create(AKind, ANumber);', 'certain LbUse.TPhone.Create (const AKind: TLabelKind; const ANumber: string)');
  CheckTarget('Result := TMail.Create(AKind, AMail);', 'certain LbUse.TMail.Create (const AKind: TLabelKind; const AMail: string)');
end;

procedure TDLV250libbind25bNestedOverloadsTest.S2NestedRecordAgainstString;
begin
  CheckTarget('Keep(Item);', 'certain LbBase.TStore.Keep (const AItem: TItem)');
end;

procedure TDLV250libbind25bNestedOverloadsTest.S3OutParameterOfNestedClass;
begin
  CheckTarget('Find(1, Node);', FIND_NODE);
  CheckTarget('FMail.Find(1, Node);', FIND_NODE);
end;

procedure TDLV250libbind25bNestedOverloadsTest.S4QualifiedNestedAlias;
begin
  CheckTarget('Actions(AArgs.Actions);', 'certain LbUse.TPicker.Actions (AAct: TArgs.TActions)');
end;

procedure TDLV250libbind25bNestedOverloadsTest.T1EveryArgumentForm;
begin
  CheckTarget('Put(Local);', PUT_KIND);
  CheckTarget('Put(FKind);', PUT_KIND);
  CheckTarget('Put(Kind);', PUT_KIND);
  CheckTarget('Put(CKind);', PUT_KIND);
  CheckTarget('Put(GetKind);', PUT_KIND);
  CheckTarget('Put(AOther.Kind);', PUT_KIND);
  CheckTarget('Put(AOther.GetKind);', PUT_KIND);
  CheckTarget('Put(AOther.Same);', PUT_KIND);
  CheckTarget('FMail.Put(FMail.GetKind);', PUT_KIND);
end;

procedure TDLV250libbind25bNestedOverloadsTest.T2SameLeafNameDifferentTypes;
begin
  CheckTarget('Take(APhone);', TAKE_PHONE);
  CheckTarget('Take(AMail);', TAKE_MAIL);
  CheckTarget('Take(AUnit);', TAKE_UNIT);
  CheckTarget('Take(FMail.Kind);', TAKE_MAIL);
  CheckTarget('Take(FMail.GetKind);', TAKE_MAIL);
end;

procedure TDLV250libbind25bNestedOverloadsTest.T3NumberSkipsNestedEnum;
begin
  CheckTarget('Put(ASmall);', 'certain LbUse.TMail.Put (AValue: Integer)');
end;

procedure TDLV250libbind25bNestedOverloadsTest.T4NestedClassAgainstObject;
begin
  CheckTarget('Hang(Node);', 'certain LbUse.TMail.Hang (ANode: TNode)');
end;

procedure TDLV250libbind25bNestedOverloadsTest.T5NestedTypeOfGenericInstance;
begin
  Assert.AreEqual('certain LbGen.TBox.TKeys.Total (AStep: Integer): Integer', Target(UNIT_GEN, 'Result := AKeys.Total(1);', 'Total'));
  Assert.AreEqual('certain LbGen.TBox.Total (AFactor: Integer): Integer', Target(UNIT_GEN, 'Inc(Result, ABox.Total(2));', 'Total'));
end;

procedure TDLV250libbind25bNestedOverloadsTest.T6ForInNestedEnumerator;
begin
  Assert.AreEqual('certain LbGen.TBagA.TEnumerator.MoveNext : Boolean', Target(UNIT_GEN, 'for var I in ABag do', 'MoveNext'));
end;

procedure TDLV250libbind25bNestedOverloadsTest.C1DescendantStaysAmbiguous;
begin
  CheckTarget('Hang(ALeaf);', NO_TARGET);
end;

procedure TDLV250libbind25bNestedOverloadsTest.C2StringOverloadUnchanged;
begin
  CheckTarget('Result := TMail.Create(ALabel, AMail);', 'certain LbUse.TMail.Create (const ALabel: string; const AMail: string)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250libbind25bNestedOverloadsTest);

end.
