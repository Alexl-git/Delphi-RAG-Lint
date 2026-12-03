unit DLT.CR.CalledfromUsesScope;

/// <summary>An unverified (name-matched) caller written by `document --apply` must come from a
/// unit that can reach the target's unit through the uses graph; a reachable unverified caller
/// must survive (the filter must not delete the bucket).</summary>
/// <remarks>Twin of tests\callresolve\run_calledfrom_uses_scope.ps1 (7 checks -> 7 tests, same
/// expectations and fixture). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_calledfrom_uses_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrCalledfromUsesScopeTest = class
  strict private
    FWork: string;
    FCrLine: string;
    FPgLine: string;
    FClsBlock: string;
    function LastCalledFrom(const pLines: TArray<string>; pLo, pHi: Integer): string;
    function IndexOfText(const pLines: TArray<string>; const pText: string): Integer;
  public
    /// <summary>Indexes the 3-unit fixture and runs one `document --unit --apply`.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>TZeiss.Create has a Called from: line.</summary>
    [Test] procedure CreateHasCalledFromLine;
    /// <summary>EXCLUDES farunit.RunOnStartup (farunit cannot use ctorunit).</summary>
    [Test] procedure CreateExcludesFarunit;
    /// <summary>INCLUDES nearunit.Build (a real caller).</summary>
    [Test] procedure CreateIncludesNearBuild;
    /// <summary>INCLUDES nearunit.Poke (untypable receiver, but nearunit uses ctorunit).</summary>
    [Test] procedure PingIncludesNearPoke;
    /// <summary>EXCLUDES farunit.Fake.</summary>
    [Test] procedure PingExcludesFarFake;
    /// <summary>The type's Used by includes nearunit.</summary>
    [Test] procedure TypeIncludesNearunit;
    /// <summary>The type's Used by excludes farunit.</summary>
    [Test] procedure TypeExcludesFarunit;
  end;

implementation

uses
  DLT.CR,
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

function TDLCrCalledfromUsesScopeTest.IndexOfText(const pLines: TArray<string>; const pText: string): Integer;
begin
  for Result:= 0 to High(pLines) do
    if pLines[Result].Contains(pText) then
      Exit;
  Result:= -1;
end;

function TDLCrCalledfromUsesScopeTest.LastCalledFrom(const pLines: TArray<string>; pLo, pHi: Integer): string;
begin
  Result:= '';
  for var I: Integer:= pLo to pHi do
    if (I >= 0) and (I <= High(pLines)) and pLines[I].Contains('Called from:') then  // dl:ok manual-inrange@da0a -- REVIEWED 2026-12-03 DTEST1a-3: bounds guard on a fixture array, clearer than a Math.InRange call
      Result:= pLines[I];
end;

procedure TDLCrCalledfromUsesScopeTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('calledfrom-uses');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'ctorunit.pas'), '''
      unit ctorunit;

      interface

      type
        TZeiss = class
        public
          constructor Create(const AText: string);
          procedure Ping(const AValue: Integer);
        end;

      implementation

      constructor TZeiss.Create(const AText: string);
      begin
        inherited Create;
      end;

      procedure TZeiss.Ping(const AValue: Integer);
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'nearunit.pas'), '''
      unit nearunit;

      interface

      procedure Build;
      procedure Poke(const AHost: TObject);

      implementation

      uses
        ctorunit;

      procedure Build;
      var
        Z: TZeiss;
      begin
        Z:= TZeiss.Create('a');
        Z.Free;
      end;

      procedure Poke(const AHost: TObject);
      begin
        { untypable receiver -> no call_edge, but this unit DOES use ctorunit }
        AHost.Ping(1);
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'farunit.pas'), '''
      unit farunit;

      interface

      procedure RunOnStartup;
      procedure Fake(const AHost: TObject);

      implementation

      procedure RunOnStartup;
      var
        Reg: TRegIniFile;
      begin
        { some OTHER type's constructor -- must never be attributed to TZeiss.Create }
        Reg:= TRegIniFile.Create('Software\X');
        Reg.Free;
      end;

      procedure Fake(const AHost: TObject);
      begin
        AHost.Ping(2);
      end;

      end.
      ''');
  var Db: string:= TPath.Combine(FWork, 'uses.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db, '--quiet'], FWork);
  // ONE --unit pass, not two --qname passes: a second apply anchors on the stale StartLine.
  var Target: string:= TPath.Combine(Src, 'ctorunit.pas');
  TCR.Document(['document', '--unit', Target, '--db', Db, '--apply', '--no-backup'], FWork);
  var Lines: TArray<string>:= TFile.ReadAllText(Target).Replace(#13#10, #10).Split([#10]);
  var ICls: Integer:= IndexOfText(Lines, 'TZeiss = class');
  var ICr: Integer:= IndexOfText(Lines, 'constructor Create');
  var IPg: Integer:= IndexOfText(Lines, 'procedure Ping');
  // The managed block sits immediately ABOVE its declaration: attribute a line to the nearest declaration BELOW it.
  FCrLine:= LastCalledFrom(Lines, 0, ICr);
  FPgLine:= LastCalledFrom(Lines, ICr + 1, IPg);
  FClsBlock:= '';
  for var I: Integer:= 0 to ICls do
    if (I >= 0) and (I <= High(Lines)) then  // dl:ok manual-inrange@2072 -- REVIEWED 2026-12-03 DTEST1a-3: bounds guard on a fixture array, clearer than a Math.InRange call
      FClsBlock:= FClsBlock + Lines[I] + #10;
end;

procedure TDLCrCalledfromUsesScopeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrCalledfromUsesScopeTest.CreateHasCalledFromLine;
begin
  Assert.IsTrue(FCrLine <> '', 'no Called from: line above TZeiss.Create');
end;

procedure TDLCrCalledfromUsesScopeTest.CreateExcludesFarunit;
begin
  Assert.IsFalse(FCrLine.Contains('farunit'), 'the section-7 bug: ' + FCrLine);
end;

procedure TDLCrCalledfromUsesScopeTest.CreateIncludesNearBuild;
begin
  Assert.IsTrue(FCrLine.Contains('nearunit.Build'), 'line: ' + FCrLine);
end;

procedure TDLCrCalledfromUsesScopeTest.PingIncludesNearPoke;
begin
  Assert.IsTrue(FPgLine.Contains('nearunit.Poke'), 'else the fix just deleted the unverified bucket; line: ' + FPgLine);
end;

procedure TDLCrCalledfromUsesScopeTest.PingExcludesFarFake;
begin
  Assert.IsFalse(FPgLine.Contains('farunit'), 'line: ' + FPgLine);
end;

procedure TDLCrCalledfromUsesScopeTest.TypeIncludesNearunit;
begin
  Assert.IsTrue(FClsBlock.Contains('nearunit'), 'block: ' + FClsBlock);
end;

procedure TDLCrCalledfromUsesScopeTest.TypeExcludesFarunit;
begin
  Assert.IsFalse(FClsBlock.Contains('farunit'), 'block: ' + FClsBlock);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrCalledfromUsesScopeTest);

end.
