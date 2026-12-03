unit DLT.Misc.QueryDescendantsExitcode;

/// <summary>`query descendants` returns a full result set and exits 0 (it used to read Names.Count after
/// Names.Free); an unknown ancestor still exits 1 so a caller can tell "no such ancestor" from "found some".</summary>
/// <remarks>Twin of tests\query\run_query_descendants_exitcode.ps1 (3 checks -> 3 tests, same expectations).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_query_descendants_exitcode.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscQueryDescendantsTest = class
  strict private
    FWork: string;
    FDb: string;
    FHitCode: Integer;
    FHitLines: TArray<string>;
    FMissCode: Integer;
    procedure RunDescendants(const pAncestor: string; out pCode: Integer; out pLines: TArray<string>);
  public
    /// <summary>Indexes the hierarchy fixture and runs both queries once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>VACUITY: the fixture really has descendants of TBase.</summary>
    [Test] procedure FixtureHasDescendants;
    /// <summary>Q1: descendants found gives exit 0.</summary>
    [Test] procedure FoundExitsZero;
    /// <summary>Q2: no descendants gives exit 1 (still a usable signal).</summary>
    [Test] procedure NoneExitsOne;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

procedure TDLMiscQueryDescendantsTest.RunDescendants(const pAncestor: string; out pCode: Integer; out pLines: TArray<string>);
begin
  var R: TDLRunResult:= TDLEngine.Run(['query', 'descendants', '--of', pAncestor, '--db', FDb], FWork);
  pCode:= R.ExitCode;
  pLines:= nil;
  for var L: string in R.StdOut.Split([#10]) do
    if (L.Trim <> '') and not L.StartsWith('(loaded defaults') then
      pLines:= pLines + [L.TrimRight([#13])];
end;

procedure TDLMiscQueryDescendantsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('querydesc');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TMisc.Put(TPath.Combine(Src, 'uShapes.pas'), TMisc.Crlf(['unit uShapes;', '', 'interface', '', 'type', '  TBase = class(TObject)',
    '  end;', '', '  TMiddle = class(TBase)', '  end;', '', '  TLeafOne = class(TMiddle)', '  end;', '', '  TLeafTwo = class(TMiddle)',
    '  end;', '', 'implementation', '', 'end.']));
  FDb:= TPath.Combine(FWork, 'desc.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb], FWork);
  RunDescendants('TBase', FHitCode, FHitLines);
  var Ignored: TArray<string>;
  RunDescendants('TNoSuchAncestorAnywhere', FMissCode, Ignored);
end;

procedure TDLMiscQueryDescendantsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscQueryDescendantsTest.FixtureHasDescendants;
begin
  var N: Integer:= 0;
  for var L: string in FHitLines do
    if L <> '(none)' then
      Inc(N);
  Assert.IsTrue(N > 0, 'stdout was: ' + TMisc.Join(FHitLines));
end;

procedure TDLMiscQueryDescendantsTest.FoundExitsZero;
begin
  Assert.AreEqual(0, FHitCode, Format('exit %d alongside %d result line(s)', [FHitCode, Length(FHitLines)]));
end;

procedure TDLMiscQueryDescendantsTest.NoneExitsOne;
begin
  Assert.AreEqual(1, FMissCode, 'exit code of an unknown ancestor');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscQueryDescendantsTest);

end.
