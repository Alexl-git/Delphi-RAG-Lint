unit DLT.D2b4.DocReturnsTypeGuard;

/// <summary>A generated returns tag states the declared type before the observed sample; a hand-written one is untouched (run_doc_returns_type_guard.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_returns_type_guard.ps1 (8 checks -> 8 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Returns tags carry the declared type (twin of run_doc_returns_type_guard.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocReturnsTypeGuardTest = class
  strict private
    FFx: TD4Fx;
    FLines: TArray<string>;
    FIdxExit: Integer;
    function ReturnsFor(const pDeclPattern: string): string;
  public
    /// <summary>Stages the fixture and applies document.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>Classify: the observed values are listed.</summary>
    [Test] procedure ClassifyObserved;
    /// <summary>Classify: the declared type is stated too.</summary>
    [Test] procedure ClassifyType;
    /// <summary>Classify: type comes before the observed sample.</summary>
    [Test] procedure ClassifyTypeFirst;
    /// <summary>Opaque: a class-typed return states its type as well.</summary>
    [Test] procedure OpaqueType;
    /// <summary>CONTROL: a single mined case still states the type.</summary>
    [Test] procedure ControlSingleCase;
    /// <summary>CONTROL: a hand-written returns is untouched.</summary>
    [Test] procedure ControlHandWritten;
    /// <summary>CONTROL: and it carries no engine marker.</summary>
    [Test] procedure ControlNoMarker;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

function TDLD2b4DocReturnsTypeGuardTest.ReturnsFor(const pDeclPattern: string): string;
begin
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(FLines) do
    if TD1.M(FLines[I], pDeclPattern) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then Exit('<decl not found>');
  var J: Integer:= Idx - 1;
  while (J >= 0) and FLines[J].TrimLeft.StartsWith('///') do
  begin
    if FLines[J].Contains('<returns>') then Exit(FLines[J].Trim);
    Dec(J);
  end;
  Result:= '<no returns tag>';
end;

procedure TDLD2b4DocReturnsTypeGuardTest.SetupFixture;
begin
  FFx:= TD4.Stage('rettype', 'uRet', [
    'unit uRet;', '', 'interface', '',
    'function Classify(AValue: Integer): Integer;', 'function Nameless: string;',
    'function Opaque(const AList: TObject): TObject;',
    '/// <returns>The author said this himself and it must survive.</returns>',
    'function HandWritten: Boolean;', '', 'implementation', '',
    'function Classify(AValue: Integer): Integer;', 'begin', '  if AValue < 0 then', '    Result := -1',
    '  else if AValue = 0 then', '    Result := 0', '  else', '    Result := 1;', 'end;', '',
    'function Nameless: string;', 'begin', '  Result := ''fixed'';', 'end;', '',
    'function Opaque(const AList: TObject): TObject;', 'begin', '  Result := AList;', 'end;', '',
    'function HandWritten: Boolean;', 'begin', '  Result := True;', 'end;', '', 'end.']);
  FIdxExit:= TD4.Reindex(FFx);
  var Ec: Integer;
  TD4.Doc(FFx, ['--unit', FFx.Pas, '--apply', '--no-backup'], Ec);
  FLines:= TD1.Lines(TD1.Get(FFx.Pas));
end;

procedure TDLD2b4DocReturnsTypeGuardTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocReturnsTypeGuardTest.FixtureIndexed;
begin
  Assert.AreEqual(0, FIdxExit, 'index exit');
end;

procedure TDLD2b4DocReturnsTypeGuardTest.ClassifyObserved;
begin
  var R: string:= ReturnsFor('^function Classify\(AValue: Integer\): Integer;');
  Assert.IsTrue(TD1.M(R, 'Observed:'), 'got=' + R);
end;

procedure TDLD2b4DocReturnsTypeGuardTest.ClassifyType;
begin
  var R: string:= ReturnsFor('^function Classify\(AValue: Integer\): Integer;');
  Assert.IsTrue(TD1.M(R, '\bInteger\b'), 'got=' + R);
end;

procedure TDLD2b4DocReturnsTypeGuardTest.ClassifyTypeFirst;
begin
  var R: string:= ReturnsFor('^function Classify\(AValue: Integer\): Integer;');
  Assert.IsTrue(TD1.M(R, 'Integer\b[^<]*Observed:'), 'got=' + R);
end;

procedure TDLD2b4DocReturnsTypeGuardTest.OpaqueType;
begin
  var R: string:= ReturnsFor('^function Opaque\(const AList: TObject\): TObject;');
  Assert.IsTrue(TD1.M(R, 'TObject') and TD1.M(R, 'Observed:'), 'got=' + R);
end;

procedure TDLD2b4DocReturnsTypeGuardTest.ControlSingleCase;
begin
  var R: string:= ReturnsFor('^function Nameless: string;');
  Assert.IsTrue(TD1.M(R, '\bstring\b') and TD1.M(R, 'Observed:'), 'got=' + R);
end;

procedure TDLD2b4DocReturnsTypeGuardTest.ControlHandWritten;
begin
  var R: string:= ReturnsFor('^function HandWritten: Boolean;');
  Assert.IsTrue(TD1.M(R, 'The author said this himself and it must survive\.'), 'got=' + R);
end;

procedure TDLD2b4DocReturnsTypeGuardTest.ControlNoMarker;
begin
  var R: string:= ReturnsFor('^function HandWritten: Boolean;');
  Assert.IsFalse(TD1.M(R, 'drag-lint:auto'), 'got=' + R);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocReturnsTypeGuardTest);

end.
