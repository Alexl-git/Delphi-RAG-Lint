unit DLT.Doc1.ExceptionTransitiveCaught;

/// <summary>A transitive exception cref is dropped when the call sits in a handler that catches it, and kept otherwise (run_doc_exception_transitive_caught.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_exception_transitive_caught.ps1 (the per-routine checks -> one test per routine and kind, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>A transitive exception cref is dropped when the call sits in a handler that catches it, and kept otherwise (run_doc_exception_transitive_caught.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1ExceptionTransitiveCaughtTest = class
  strict private
    FWork: string;
    FDocs: TArray<string>;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>CatchAll renders a doc block.</summary>
    [Test] procedure CatchAllRendersBlock;
    /// <summary>CatchAll has no EBoom cref.</summary>
    [Test] procedure CatchAllNoCref;
    /// <summary>CatchBare renders a doc block.</summary>
    [Test] procedure CatchBareRendersBlock;
    /// <summary>CatchBare has no EBoom cref.</summary>
    [Test] procedure CatchBareNoCref;
    /// <summary>CatchExact renders a doc block.</summary>
    [Test] procedure CatchExactRendersBlock;
    /// <summary>CatchExact has no EBoom cref.</summary>
    [Test] procedure CatchExactNoCref;
    /// <summary>CatchNested renders a doc block.</summary>
    [Test] procedure CatchNestedRendersBlock;
    /// <summary>CatchNested has no EBoom cref.</summary>
    [Test] procedure CatchNestedNoCref;
    /// <summary>CatchElse renders a doc block.</summary>
    [Test] procedure CatchElseRendersBlock;
    /// <summary>CatchElse has no EBoom cref.</summary>
    [Test] procedure CatchElseNoCref;
    /// <summary>CatchOther keeps the via EBoom cref.</summary>
    [Test] procedure CatchOtherKeepsVia;
    /// <summary>CatchReraise keeps the via EBoom cref.</summary>
    [Test] procedure CatchReraiseKeepsVia;
    /// <summary>CallInHandler keeps the via EBoom cref.</summary>
    [Test] procedure CallInHandlerKeepsVia;
    /// <summary>CallOutside keeps the via EBoom cref.</summary>
    [Test] procedure CallOutsideKeepsVia;
    /// <summary>FinallyOnly keeps the via EBoom cref.</summary>
    [Test] procedure FinallyOnlyKeepsVia;
    /// <summary>Mixed keeps the via EBoom cref.</summary>
    [Test] procedure MixedKeepsVia;
    /// <summary>Raiser keeps its own-body EBoom cref.</summary>
    [Test] procedure RaiserKeepsOwnCref;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  System.RegularExpressions;

  const
    VIA_TAG = 'cref="EBoom"><!-- drag-lint:auto exc -->via transitive_caught.Raiser';

  const
    NAMES: array[0..11] of string = ('CatchAll', 'CatchBare', 'CatchExact', 'CatchNested', 'CatchElse', 'CatchOther', 'CatchReraise', 'CallInHandler', 'CallOutside', 'FinallyOnly', 'Mixed', 'Raiser');

  function Doc(const pDocs: TArray<string>; const pName: string): string;
  begin
    Result:= '';
    for var I: Integer:= 0 to High(NAMES) do
      if (NAMES[I] = pName) and (I < Length(pDocs)) then
        Exit(pDocs[I]);
  end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('exctrans', ['tests\autodoc\fixtures\docdrift\transitive_caught.pas'], Src);
  var Db: string:= FWork + '\w.sqlite';
  TFX.Index(Src, Db, FWork);
  for var N: string in NAMES do
  begin
    var Raw: string:= TD1.Spawn(['document', '--qname', 'transitive_caught.' + N, '--db', Db], FWork).StdOut;
    FDocs:= FDocs + [TD1.Flat(TRegEx.Replace(Raw, '\r?\n\s*///\s?', ' '))];
  end;
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchAllRendersBlock;
begin
  Assert.IsTrue(TD1.M(Doc(FDocs, 'CatchAll'), '<summary>'), Doc(FDocs, 'CatchAll'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchAllNoCref;
begin
  Assert.IsFalse(Doc(FDocs, 'CatchAll').Contains('cref="EBoom"'), Doc(FDocs, 'CatchAll'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchBareRendersBlock;
begin
  Assert.IsTrue(TD1.M(Doc(FDocs, 'CatchBare'), '<summary>'), Doc(FDocs, 'CatchBare'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchBareNoCref;
begin
  Assert.IsFalse(Doc(FDocs, 'CatchBare').Contains('cref="EBoom"'), Doc(FDocs, 'CatchBare'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchExactRendersBlock;
begin
  Assert.IsTrue(TD1.M(Doc(FDocs, 'CatchExact'), '<summary>'), Doc(FDocs, 'CatchExact'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchExactNoCref;
begin
  Assert.IsFalse(Doc(FDocs, 'CatchExact').Contains('cref="EBoom"'), Doc(FDocs, 'CatchExact'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchNestedRendersBlock;
begin
  Assert.IsTrue(TD1.M(Doc(FDocs, 'CatchNested'), '<summary>'), Doc(FDocs, 'CatchNested'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchNestedNoCref;
begin
  Assert.IsFalse(Doc(FDocs, 'CatchNested').Contains('cref="EBoom"'), Doc(FDocs, 'CatchNested'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchElseRendersBlock;
begin
  Assert.IsTrue(TD1.M(Doc(FDocs, 'CatchElse'), '<summary>'), Doc(FDocs, 'CatchElse'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchElseNoCref;
begin
  Assert.IsFalse(Doc(FDocs, 'CatchElse').Contains('cref="EBoom"'), Doc(FDocs, 'CatchElse'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchOtherKeepsVia;
begin
  Assert.IsTrue(Doc(FDocs, 'CatchOther').Contains(VIA_TAG), Doc(FDocs, 'CatchOther'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CatchReraiseKeepsVia;
begin
  Assert.IsTrue(Doc(FDocs, 'CatchReraise').Contains(VIA_TAG), Doc(FDocs, 'CatchReraise'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CallInHandlerKeepsVia;
begin
  Assert.IsTrue(Doc(FDocs, 'CallInHandler').Contains(VIA_TAG), Doc(FDocs, 'CallInHandler'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.CallOutsideKeepsVia;
begin
  Assert.IsTrue(Doc(FDocs, 'CallOutside').Contains(VIA_TAG), Doc(FDocs, 'CallOutside'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.FinallyOnlyKeepsVia;
begin
  Assert.IsTrue(Doc(FDocs, 'FinallyOnly').Contains(VIA_TAG), Doc(FDocs, 'FinallyOnly'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.MixedKeepsVia;
begin
  Assert.IsTrue(Doc(FDocs, 'Mixed').Contains(VIA_TAG), Doc(FDocs, 'Mixed'));
end;

procedure TDLDoc1ExceptionTransitiveCaughtTest.RaiserKeepsOwnCref;
begin
  Assert.IsTrue(TD1.M(Doc(FDocs, 'Raiser'), 'cref="EBoom"><!-- drag-lint:auto exc -->boom'), Doc(FDocs, 'Raiser'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1ExceptionTransitiveCaughtTest);

end.
