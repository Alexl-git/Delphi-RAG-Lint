unit DLT.Misc.QueryImplementorsAlias;

/// <summary>`query implementors` is an alias of the `implementors` verb: same stdout and exit code, the
/// --name form equals --target, and a misspelt subcommand still exits 2 (positive control).</summary>
/// <remarks>Twin of tests\query\run_query_implementors_alias.ps1 (5 checks -> 5 tests, same expectations).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_query_implementors_alias.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscQueryImplementorsAliasTest = class
  strict private
    FWork: string;
    FDb: string;
    FTop: string;
    FTopCode: Integer;
    FAlias: string;
    FAliasCode: Integer;
    FByName: string;
    FByNameCode: Integer;
    FBadCode: Integer;
    function Run(const pArgs: array of string; out pCode: Integer): string;
  public
    /// <summary>Indexes the fixture and runs the four commands once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>VACUITY: the top-level verb names TCircle.</summary>
    [Test] procedure TopLevelNamesImplementor;
    /// <summary>A1: query implementors --target exits 0.</summary>
    [Test] procedure AliasExitsZero;
    /// <summary>A2: alias output is identical to the verb.</summary>
    [Test] procedure AliasOutputIdentical;
    /// <summary>A3: --name equals --target.</summary>
    [Test] procedure NameEqualsTarget;
    /// <summary>A4: POSITIVE CONTROL: a misspelt subcommand still exits 2.</summary>
    [Test] procedure MisspeltSubcommandExitsTwo;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

function TDLMiscQueryImplementorsAliasTest.Run(const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, FWork);
  pCode:= R.ExitCode;
  Result:= R.StdOut.Trim;
end;

procedure TDLMiscQueryImplementorsAliasTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('queryimpl');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TMisc.Put(TPath.Combine(Src, 'uImpl.pas'), TMisc.Crlf(['unit uImpl;', '', 'interface', '', 'type', '  IShape = interface',
    '    procedure Draw;', '  end;', '', '  TCircle = class(TInterfacedObject, IShape)', '    procedure Draw;', '  end;', '',
    'implementation', '', 'procedure TCircle.Draw;', 'begin', 'end;', '', 'end.']));
  FDb:= TPath.Combine(FWork, 'impl.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb], FWork);
  FTop:= Run(['implementors', '--target', 'IShape', '--db', FDb], FTopCode);
  FAlias:= Run(['query', 'implementors', '--target', 'IShape', '--db', FDb], FAliasCode);
  FByName:= Run(['query', 'implementors', '--name', 'IShape', '--db', FDb], FByNameCode);
  Run(['query', 'implementorz', '--target', 'IShape', '--db', FDb], FBadCode);
end;

procedure TDLMiscQueryImplementorsAliasTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscQueryImplementorsAliasTest.TopLevelNamesImplementor;
begin
  Assert.IsTrue((FTopCode = 0) and FTop.Contains('TCircle'), Format('exit %d: %s', [FTopCode, FTop]));
end;

procedure TDLMiscQueryImplementorsAliasTest.AliasExitsZero;
begin
  Assert.AreEqual(0, FAliasCode, 'exit code: ' + FAlias);
end;

procedure TDLMiscQueryImplementorsAliasTest.AliasOutputIdentical;
begin
  Assert.AreEqual(FTop, FAlias, False, 'alias output');
end;

procedure TDLMiscQueryImplementorsAliasTest.NameEqualsTarget;
begin
  Assert.IsTrue((FByNameCode = 0) and (FByName = FTop), Format('exit %d: %s', [FByNameCode, FByName]));
end;

procedure TDLMiscQueryImplementorsAliasTest.MisspeltSubcommandExitsTwo;
begin
  Assert.AreEqual(2, FBadCode, 'exit code');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscQueryImplementorsAliasTest);

end.
