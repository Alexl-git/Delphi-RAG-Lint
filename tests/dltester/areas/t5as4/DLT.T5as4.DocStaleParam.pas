unit DLT.T5as4.DocStaleParam;

/// <summary>Twin of run_doc_stale_param.ps1: `document --apply` on a doc comment carrying two params that are not in the signature drops the managed one and keeps (flagged) the hand-typed one.</summary>
/// <remarks>Fixture tests\autodoc\fixtures\doc_stale_param.pas (Handle(X) with a managed `Old` param, a hand-typed `Gone` param and the real param X). 6 runner checks -> 6 tests, 1:1. The engine runs in-process. Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_doc_stale_param.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4DocStaleParamTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Stages the fixture, indexes it and applies the document verb once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('apply: reports extended', 'c1')]
    [TestCase('managed "Old" param DROPPED (not in signature)', 'c2')]
    [TestCase('hand-typed "Gone" param KEPT with "param no longer exists" flag', 'c3')]
    [TestCase('real param "X" preserved (hand desc "The kept param.")', 'c4')]
    [TestCase('facts block inserted (Called from: doc_stale_param.UseHandle)', 'c5')]
    [TestCase('no "TODO" text anywhere in the output', 'c6')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc1.Util;

procedure TDLT5as4DocStaleParamTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Src: string;
  var Work: string:= TFX.Stage('t5stale', ['tests\autodoc\fixtures\doc_stale_param.pas'], Src);
  var Db: string:= TPath.Combine(Work, 'stale.sqlite');
  TFX.Index(Src, Db, Work);
  var Ap: string:= TFX.Document(['document', '--qname', 'doc_stale_param.Handle', '--db', Db, '--apply'], Work).StdOut;
  FRec.Add('c1', TRegEx.IsMatch(Ap, 'doc: extended -- \d+ edit\(s\) applied', [roIgnoreCase]), Ap);
  var Txt: string:= TD1.Get(TPath.Combine(Src, 'doc_stale_param.pas'));
  FRec.Add('c2', not TD1.M(Txt, '<param name="Old">'), Txt);
  FRec.Add('c3', TD1.M(Txt, '<param name="Gone">Real desc\.</param>\s*<!-- drag-lint: param no longer exists -->'), Txt);
  FRec.Add('c4', Txt.Contains('/// <param name="X">The kept param.</param>'), Txt);
  FRec.Add('c5', Txt.Contains('<!-- drag-lint:auto BEGIN -->') and TD1.M(Txt, 'Called from:.*doc_stale_param\.UseHandle'), Txt);
  FRec.Add('c6', not TD1.MC(Txt, 'TODO'), Txt);
end;

procedure TDLT5as4DocStaleParamTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4DocStaleParamTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4DocStaleParamTest);

end.
