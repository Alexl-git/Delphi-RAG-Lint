unit DLT.T2g1.NamedArgOwnership;

/// <summary>Grammar v1.4.9 exprArgNamed: an Automation named argument `Foo(Name := Value)` hands on the VALUE, never the label. object-leak and
/// field-created-not-freed judge the value (`Sheet.Take(Obj := O)` and `V.Add(Item := FItem)` are clean); positive controls: a never
/// handed-on local / field and a name that is only a LABEL (`Sheet.Take(L := 1)`, `V.Add(FLabel := 0)`) still fire; the positional twins stay
/// clean; the autofix dry run proposes no FreeAndNil for a handed-on field and still proposes FreeAndNil(FNever).</summary>
/// <remarks>Twin of tests\autotest\run_named_arg_ownership.ps1, complete (12 checks, one test each). Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_named_arg_ownership.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1NamedArgOwnershipTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the lint once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure G1NamedArgOwnCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.T2g1.Common;

const
  SRC = 'unit uNamedArgOwn;'#10#10'interface'#10#10'type'#10'  TOwner = class'#10'  private'#10'    FItem: TObject;'#10'    FPos: TObject;'#10'    FNever: TObject;'#10'    FLabel: TObject;'#10 +
    '  public'#10'    constructor Create;'#10'    destructor Destroy; override;'#10'  end;'#10#10'procedure HandOnNamed(const Sheet: OleVariant);'#10 +
    'procedure HandOnPositional(const Sheet: OleVariant);'#10'procedure NeverHandedOn(const Sheet: OleVariant);'#10'procedure LabelOnly(const Sheet: OleVariant);'#10#10 +
    'implementation'#10#10'constructor TOwner.Create;'#10'begin'#10'  inherited Create;'#10'  FItem := TObject.Create;'#10'  FPos := TObject.Create;'#10'  FNever := TObject.Create;'#10 +
    '  FLabel := TObject.Create;'#10'end;'#10#10'destructor TOwner.Destroy;'#10'var'#10'  V: OleVariant;'#10'begin'#10'  V.Add(Item := FItem);'#10'  V.Add(FPos);'#10'  V.Add(FLabel := 0);'#10 +
    '  inherited Destroy;'#10'end;'#10#10'procedure HandOnNamed(const Sheet: OleVariant);'#10'var'#10'  O: TObject;'#10'begin'#10'  O := TObject.Create;'#10'  Sheet.Take(Obj := O);'#10'end;'#10#10 +
    'procedure HandOnPositional(const Sheet: OleVariant);'#10'var'#10'  P: TObject;'#10'begin'#10'  P := TObject.Create;'#10'  Sheet.Take(P);'#10'end;'#10#10 +
    'procedure NeverHandedOn(const Sheet: OleVariant);'#10'var'#10'  N: TObject;'#10'begin'#10'  N := TObject.Create;'#10'  Sheet.Take(0);'#10'end;'#10#10 +
    'procedure LabelOnly(const Sheet: OleVariant);'#10'var'#10'  L: TObject;'#10'begin'#10'  L := TObject.Create;'#10'  Sheet.Take(L := 1);'#10'end;'#10#10'end.'#10;

procedure TDLT2g1NamedArgOwnershipTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1namedown');
  try
    Fx.Put('uNamedArgOwn.pas', SRC);
    var Pas: string:= Fx.P('uNamedArgOwn.pas');
    var R: TDLRunResult:= TT2g.Eng(Fx, ['lint', Pas, '--json']);
    var Total: Integer;
    var Leak: TArray<string>:= TT2g.LintValues(R.StdOut, 'object-leak', '', 'Object "(\w+)"', Total);
    var Field: TArray<string>:= TT2g.LintValues(R.StdOut, 'field-created-not-freed', '', 'Field (\w+) ', Total);
    var Msg: string:= Format('object-leak: [%s] field-created-not-freed: [%s]', [string.Join(', ', Leak), string.Join(', ', Field)]);
    FRec.Add('lint --json answered (non-empty array)', Total > 0, 'rows=' + IntToStr(Total) + ' ' + R.StdErr);
    FRec.Add('object-leak NOT reported for O (Sheet.Take(Obj := O))', not MatchText('o', Leak), Msg);
    FRec.Add('field-created-not-freed NOT reported for FItem (V.Add(Item := FItem))', not MatchText('fitem', Field), Msg);
    FRec.Add('object-leak NOT reported for P (Sheet.Take(P))', not MatchText('p', Leak), Msg);
    FRec.Add('field-created-not-freed NOT reported for FPos (V.Add(FPos))', not MatchText('fpos', Field), Msg);
    FRec.Add('object-leak IS reported for N (never handed on)', MatchText('n', Leak), Msg);
    FRec.Add('object-leak IS reported for L (only a LABEL)', MatchText('l', Leak), Msg);
    FRec.Add('field-created-not-freed IS reported for FNever', MatchText('fnever', Field), Msg);
    FRec.Add('field-created-not-freed IS reported for FLabel', MatchText('flabel', Field), Msg);
    var Fix: string:= TT2g.Eng(Fx, ['lint', '--in', Pas, '--fix', '--fix-rule', 'field-created-not-freed']).StdOut;
    FRec.Add('the fix plan answered', C4Rx(Fix, 'File:'), Fix);
    FRec.Add('NO FreeAndNil(FItem) proposed', not C4Rx(Fix, 'FreeAndNil\(FItem\)'), Fix);
    FRec.Add('FreeAndNil(FNever) IS proposed (positive control)', C4Rx(Fix, 'FreeAndNil\(FNever\)'), Fix);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1NamedArgOwnershipTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1NamedArgOwnershipTest.G1NamedArgOwnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1NamedArgOwnCheck', ['lint --json answered (non-empty array)', 'object-leak NOT reported for O (Sheet.Take(Obj := O))',
    'field-created-not-freed NOT reported for FItem (V.Add(Item := FItem))', 'object-leak NOT reported for P (Sheet.Take(P))', 'field-created-not-freed NOT reported for FPos (V.Add(FPos))',
    'object-leak IS reported for N (never handed on)', 'object-leak IS reported for L (only a LABEL)', 'field-created-not-freed IS reported for FNever',
    'field-created-not-freed IS reported for FLabel', 'the fix plan answered', 'NO FreeAndNil(FItem) proposed', 'FreeAndNil(FNever) IS proposed (positive control)']);
  TDUnitX.RegisterTestFixture(TDLT2g1NamedArgOwnershipTest);

end.
