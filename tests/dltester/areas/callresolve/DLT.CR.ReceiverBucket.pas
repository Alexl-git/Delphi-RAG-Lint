unit DLT.CR.ReceiverBucket;

/// <summary>The unverified "Called from:" bucket filters out constructor calls whose receiver
/// is another type (including generic receivers) while keeping the real callers, bare and
/// fully qualified ones, which now resolve certain.</summary>
/// <remarks>Twin of tests\callresolve\run_receiver_bucket.ps1 (10 executed checks -> 10 tests;
/// the FABRICATED loop over four callers is four tests; same expectations; fixture
/// fixtures\receiver_bucket.pas). `document` runs in-process: since 1.66 INPROC its fact memos follow the store's
/// identity, so the id-shifting filler unit this twin staged around that defect is gone. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_receiver_bucket.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrReceiverBucketTest = class
  strict private
    FWork: string;
    FQueryExit: Integer;
    FCalledFrom: string;
  public
    /// <summary>Indexes the fixture and reads `document --unit` once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index ran and the fixture is queryable.</summary>
    [Test] procedure FixtureIsQueryable;
    /// <summary>A Called from: line was generated.</summary>
    [Test] procedure CalledFromLineGenerated;
    /// <summary>REAL: MakeOne is listed.</summary>
    [Test] procedure MakeOneListed;
    /// <summary>REAL: MakeQualified survives (fully qualified receiver).</summary>
    [Test] procedure MakeQualifiedSurvives;
    /// <summary>Both callers are RESOLVED (no uncertainty marker anywhere on the line).</summary>
    [Test] procedure NoUncertaintyMarker;
    /// <summary>FABRICATED: a noise caller is NOT listed.</summary>
    /// <param name="pName">The noise routine name.</param>
    [Test]
    [TestCase('NoiseA', 'NoiseA')]
    [TestCase('NoiseB', 'NoiseB')]
    [TestCase('NoiseC', 'NoiseC')]
    [TestCase('NoiseGeneric', 'NoiseGeneric')]
    procedure FabricatedNotListed(const pName: string);
    /// <summary>The caller list is EXACTLY {MakeOne, MakeQualified}.</summary>
    [Test] procedure ListIsExactlyTheTwoReal;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrReceiverBucketTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('receiverbucket', ['receiver_bucket.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'rcv.sqlite');
  TCR.Index(Src, Db, FWork);
  FQueryExit:= TDLEngine.Run(['query', '--name', 'Create', '--db', Db, '--json'], FWork).ExitCode;
  var Doc: string:= TCR.Document(['document', '--unit', TPath.Combine(Src, 'receiver_bucket.pas'), '--db', Db], FWork).StdOut;
  FCalledFrom:= '';
  for var L: string in Doc.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('Called from:') then
    begin
      FCalledFrom:= L;
      Break;
    end;
end;

procedure TDLCrReceiverBucketTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrReceiverBucketTest.FixtureIsQueryable;
begin
  Assert.AreEqual(0, FQueryExit, 'query exit code');
end;

procedure TDLCrReceiverBucketTest.CalledFromLineGenerated;
begin
  Assert.IsTrue(FCalledFrom <> '', 'no Called from: line');
end;

procedure TDLCrReceiverBucketTest.MakeOneListed;
begin
  Assert.IsTrue(FCalledFrom.Contains('receiver_bucket.MakeOne'), FCalledFrom);
end;

procedure TDLCrReceiverBucketTest.MakeQualifiedSurvives;
begin
  Assert.IsTrue(FCalledFrom.Contains('receiver_bucket.MakeQualified'), FCalledFrom);
end;

procedure TDLCrReceiverBucketTest.NoUncertaintyMarker;
begin
  Assert.IsTrue(FCalledFrom <> '', 'positive control: the line exists');
  Assert.IsFalse(FCalledFrom.Contains('?'), FCalledFrom);
end;

procedure TDLCrReceiverBucketTest.FabricatedNotListed(const pName: string);
begin
  Assert.IsTrue(FCalledFrom <> '', 'positive control: the line exists');
  Assert.IsFalse(FCalledFrom.Contains('receiver_bucket.' + pName), FCalledFrom);
end;

procedure TDLCrReceiverBucketTest.ListIsExactlyTheTwoReal;
begin
  // A caller entry is 'receiver_bucket.NAME (file)': require the following ' (' so the file name is not scraped.
  var Names: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(FCalledFrom, 'receiver_bucket\.(\w+) \(') do
      if not Names.Contains(M.Groups[1].Value) then
        Names.Add(M.Groups[1].Value);
    Names.Sort;
    Assert.AreEqual('MakeOne,MakeQualified', string.Join(',', Names.ToArray), 'caller list');
  finally
    Names.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrReceiverBucketTest);

end.
