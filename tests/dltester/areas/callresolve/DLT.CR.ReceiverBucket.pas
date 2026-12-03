unit DLT.CR.ReceiverBucket;

/// <summary>The unverified "Called from:" bucket filters out constructor calls whose receiver
/// is another type (including generic receivers) while keeping the real callers, bare and
/// fully qualified ones, which now resolve certain.</summary>
/// <remarks>Twin of tests\callresolve\run_receiver_bucket.ps1 (10 executed checks -> 10 tests;
/// the FABRICATED loop over four callers is four tests; same expectations; fixture
/// fixtures\receiver_bucket.pas). ENGINE DEFECT WORKAROUND: the in-process `document` verb keeps a cache keyed by
/// symbol/ref ids that is NOT reset when another --db is opened, so after any earlier `document` run in the same
/// process the "Called from:" line shows the earlier database callers (repro: fixture CalledfromUsesScope, then this
/// one without the filler). The fixture is therefore staged with an extra unit a_filler.pas of 200 empty routines so
/// its ids lie above those of any small fixture. Category callresolve.</remarks>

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

const
  /// Padding routines that shift the fixture's symbol ids (see the remarks of the fixture class).
  FILLER_ROUTINES = 200;  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: pad size, only has to exceed the symbol count of any other fixture

procedure TDLCrReceiverBucketTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('receiverbucket', ['receiver_bucket.pas'], Src);
  // WORKAROUND (engine defect, see remarks): shift the symbol ids of the fixture past those of any earlier in-process database.
  var Filler: string:= 'unit a_filler;'#13#10'interface'#13#10;
  for var I: Integer:= 1 to FILLER_ROUTINES do
    Filler:= Filler + 'procedure Pad' + IntToStr(I) + ';'#13#10;
  Filler:= Filler + 'implementation'#13#10;
  for var I: Integer:= 1 to FILLER_ROUTINES do
    Filler:= Filler + 'procedure Pad' + IntToStr(I) + '; begin end;'#13#10;
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'a_filler.pas'), Filler + 'end.'#13#10);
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
