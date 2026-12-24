unit DLT.Doc1.CtorBodyless;

/// <summary>doc-drift scope fixes -- a constructor needs no returns tag, an interface method is not graded for a body that never raises -- plus the controls (run_doc_ctor_bodyless.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_ctor_bodyless.ps1 (14 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>doc-drift scope fixes -- a constructor needs no returns tag, an interface method is not graded for a body that never raises -- plus the controls (run_doc_ctor_bodyless.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1CtorBodylessTest = class
  strict private
    FWork: string;
    FSrc: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FCtor: TArray<TD1Drift>;
    FIface: TArray<TD1Drift>;
    FNamed: TArray<TD1Drift>;
    FBogus: TArray<TD1Drift>;
    FCtor2: TArray<TD1Drift>;
    FText: string;
    FCtorIdx: Integer;
    FCtorDoc: string;
    FNamedDoc: string;
    FMd5First: string;
    FMd5Second: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>FIX 1: constructor draws NO "no <returns> tag" finding.</summary>
    [Test] procedure CtorNoReturnsFinding;
    /// <summary>FIX 2: interface method draws NO "body never raises it" finding.</summary>
    [Test] procedure InterfaceNoNeverRaises;
    /// <summary>CONTROL: a real function with no <returns> is STILL reported.</summary>
    [Test] procedure NamedStillReported;
    /// <summary>CONTROL: a routine WITH a body that never raises its documented cref is STILL reported.</summary>
    [Test] procedure BogusStillReported;
    /// <summary>document --apply exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>SETUP: found the constructor declaration.</summary>
    [Test] procedure CtorDeclFound;
    /// <summary>the constructor has a doc block.</summary>
    [Test] procedure CtorHasDocBlock;
    /// <summary>and that block identifies it as a constructor.</summary>
    [Test] procedure CtorBlockSaysConstructor;
    /// <summary>CONTROL: a plain function gets NO constructor marker.</summary>
    [Test] procedure NamedHasNoConstructorMarker;
    /// <summary>the interface method keeps its hand-written exception cref verbatim.</summary>
    [Test] procedure InterfaceKeepsHandWrittenException;
    /// <summary>IDEMPOTENT: reindex + a second --apply is byte-identical.</summary>
    [Test] procedure SecondApplyByteIdentical;
    /// <summary>constructor is still clean after a second apply.</summary>
    [Test] procedure CtorCleanAfterSecondApply;
    /// <summary>every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure DocLinesAscii;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  System.Math;

  const
    SOURCE =
      'unit ctorbody;' + #10 +
      'interface' + #10 +
      'type' + #10 +
      '  IThing = interface' + #10 +
      '    /// <summary>Removes every row. Implementors talk to the database.</summary>' + #10 +
      '    /// <exception cref="EDatabaseError">Raised when the delete cannot be applied.</exception>' + #10 +
      '    function ClearAll: Integer;' + #10 +
      '  end;' + #10 +
      '  TThing = class(TInterfacedObject, IThing)' + #10 +
      '  public' + #10 +
      '    /// <summary>Builds an empty thing.</summary>' + #10 +
      '    constructor Create;' + #10 +
      '    destructor Destroy; override;' + #10 +
      '    function ClearAll: Integer;' + #10 +
      '    /// <summary>A real function, documented, with no returns tag.</summary>' + #10 +
      '    /// <param name="pKey">The key.</param>' + #10 +
      '    function Named(pKey: Integer): string;' + #10 +
      '    /// <summary>Documents an exception its body demonstrably never raises.</summary>' + #10 +
      '    /// <exception cref="ENeverRaised">Claimed by a human, raised by nobody.</exception>' + #10 +
      '    function Bogus: Integer;' + #10 +
      '  end;' + #10 +
      'implementation' + #10 +
      'constructor TThing.Create;' + #10 +
      'begin' + #10 +
      '  inherited Create;' + #10 +
      'end;' + #10 +
      'destructor TThing.Destroy;' + #10 +
      'begin' + #10 +
      '  inherited;' + #10 +
      'end;' + #10 +
      'function TThing.ClearAll: Integer;' + #10 +
      'begin' + #10 +
      '  Result:= 0;' + #10 +
      'end;' + #10 +
      'function TThing.Named(pKey: Integer): string;' + #10 +
      'begin' + #10 +
      '  Result:= ''x'';' + #10 +
      'end;' + #10 +
      'function TThing.Bogus: Integer;' + #10 +
      'begin' + #10 +
      '  Result:= 1;' + #10 +
      'end;' + #10 +
      'end.' + #10;

  function Count(const pRows: TArray<TD1Drift>; const pLike: string): Integer;
  begin
    Result:= 0;
    for var R: TD1Drift in pRows do
      if TD1.M(R.Detail, pLike) then
        Inc(Result);
  end;

  function Details(const pRows: TArray<TD1Drift>): string;
  begin
    Result:= '';
    for var R: TD1Drift in pRows do
      Result:= Result + (if Result = '' then '' else ' | ') + R.Detail;
  end;

  function DocAboveLine(const pLines: TArray<string>; pIdx: Integer): string;
  begin
    Result:= '';
    if pIdx <= 0 then Exit;
    var J: Integer:= pIdx - 1;
    while InRange(J, 0, High(pLines)) and TD1.M(pLines[J], '^\s*///') do
    begin
      Result:= pLines[J] + #10 + Result;
      Dec(J);
    end;
  end;

procedure TDLDoc1CtorBodylessTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('ctorbody', Dir);
  FSrc:= Dir + '\ctorbody.pas';
  var Db: string:= FWork + '\c.sqlite';
  TD1.Put(FSrc, SOURCE);
  FIdxRc:= TD1.Idx(Dir, Db, FWork);
  FCtor:= TD1.Drift(Db, FWork, 'ctorbody.TThing.Create');
  FIface:= TD1.Drift(Db, FWork, 'ctorbody.IThing.ClearAll');
  FNamed:= TD1.Drift(Db, FWork, 'ctorbody.TThing.Named');
  FBogus:= TD1.Drift(Db, FWork, 'ctorbody.TThing.Bogus');
  FApplyRc:= TD1.Spawn(['document', '--unit', FSrc, '--db', Db, '--apply'], FWork).ExitCode;
  FMd5First:= TD1.Md5(FSrc);
  FText:= TD1.Get(FSrc);
  var Lines: TArray<string>:= TD1.Lines(FText);
  FCtorIdx:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if TD1.M(Lines[I], '^\s*constructor Create;\s*$') then
    begin
      FCtorIdx:= I;
      Break;
    end;
  FCtorDoc:= DocAboveLine(Lines, FCtorIdx);
  for var I: Integer:= 0 to High(Lines) do
    if TD1.M(Lines[I], '^\s*function Named\(pKey: Integer\): string;\s*$') then
    begin
      FNamedDoc:= DocAboveLine(Lines, I);
      Break;
    end;
  TD1.Idx(Dir, Db, FWork);
  TD1.Spawn(['document', '--unit', FSrc, '--db', Db, '--apply'], FWork);
  FMd5Second:= TD1.Md5(FSrc);
  FCtor2:= TD1.Drift(Db, FWork, 'ctorbody.TThing.Create');
end;

procedure TDLDoc1CtorBodylessTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1CtorBodylessTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1CtorBodylessTest.CtorNoReturnsFinding;
begin
  Assert.AreEqual(0, Count(FCtor, 'no <returns> tag'), Details(FCtor));
end;

procedure TDLDoc1CtorBodylessTest.InterfaceNoNeverRaises;
begin
  Assert.AreEqual(0, Count(FIface, 'never raises it'), Details(FIface));
end;

procedure TDLDoc1CtorBodylessTest.NamedStillReported;
begin
  Assert.IsTrue(Count(FNamed, 'no <returns> tag') >= 1, Details(FNamed));
end;

procedure TDLDoc1CtorBodylessTest.BogusStillReported;
begin
  Assert.IsTrue(Count(FBogus, 'ENeverRaised') >= 1, Details(FBogus));
end;

procedure TDLDoc1CtorBodylessTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLDoc1CtorBodylessTest.CtorDeclFound;
begin
  Assert.IsTrue(FCtorIdx >= 0, 'constructor line');
end;

procedure TDLDoc1CtorBodylessTest.CtorHasDocBlock;
begin
  Assert.AreNotEqual('', FCtorDoc.Trim, FCtorDoc);
end;

procedure TDLDoc1CtorBodylessTest.CtorBlockSaysConstructor;
begin
  Assert.IsTrue(TD1.M(FCtorDoc, 'constructor'), FCtorDoc);
end;

procedure TDLDoc1CtorBodylessTest.NamedHasNoConstructorMarker;
begin
  Assert.IsFalse(TD1.M(FNamedDoc, 'constructor'), FNamedDoc);
end;

procedure TDLDoc1CtorBodylessTest.InterfaceKeepsHandWrittenException;
begin
  Assert.IsTrue(TD1.M(FText, '<exception cref="EDatabaseError">Raised when the delete cannot be applied\.</exception>'), FText);
end;

procedure TDLDoc1CtorBodylessTest.SecondApplyByteIdentical;
begin
  Assert.AreEqual(FMd5First, FMd5Second, 'md5');
end;

procedure TDLDoc1CtorBodylessTest.CtorCleanAfterSecondApply;
begin
  Assert.AreEqual(0, Count(FCtor2, 'no <returns> tag'), Details(FCtor2));
end;

procedure TDLDoc1CtorBodylessTest.DocLinesAscii;
begin
  var Bad: Integer:= 0;
  for var L: string in TD1.Lines(FText) do
    if TD1.M(L, '^\s*///') then
      for var C: Char in L do
        if C > '~' then Inc(Bad);
  Assert.AreEqual(0, Bad, 'non-ASCII chars in /// lines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1CtorBodylessTest);

end.
