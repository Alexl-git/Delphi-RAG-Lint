unit DLT.Misc.IndexIncludeDefines;

/// <summary>A {$DEFINE} inside an {$I} include must reach the including unit on the INDEX path
/// (viainc parses clean), with an inline-define control and a no-include control that must still fail.</summary>
/// <remarks>Twin of tests\preprocess\run_index_include_defines.ps1 (5 checks -> 5 tests, same
/// expectations). Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_index_include_defines.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscIndexIncludeDefinesTest = class
  strict private
    FWork: string;
    FOut: string;
    function Stat(const pFile: string; out pSym, pRefs, pErr: Integer): Boolean;
  public
    /// <summary>Indexes the inc_defines fixture folder once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY: all three fixtures were indexed.</summary>
    [Test] procedure SanityAllIndexed;
    /// <summary>RED: viainc.pas parses (include DEFINE reached the unit).</summary>
    [Test] procedure ViaincParses;
    /// <summary>RED: viainc.pas yields symbols.</summary>
    [Test] procedure ViaincHasSymbols;
    /// <summary>CONTROL+: inlinedef.pas still parses.</summary>
    [Test] procedure InlineDefControl;
    /// <summary>CONTROL-: noinc.pas still fails (no global seeding, no cross-file leak).</summary>
    [Test] procedure NoIncStillFails;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.WorkDir;

function TDLMiscIndexIncludeDefinesTest.Stat(const pFile: string; out pSym, pRefs, pErr: Integer): Boolean;
begin
  pSym:= 0;
  pRefs:= 0;
  pErr:= 0;
  var M: TMatch:= TRegEx.Match(FOut, TRegEx.Escape(pFile) + '\s*->\s*(\d+) symbols, (\d+) refs, (\d+) errors');
  Result:= M.Success;
  if Result then
  begin
    pSym:= StrToInt(M.Groups[1].Value);
    pRefs:= StrToInt(M.Groups[2].Value);
    pErr:= StrToInt(M.Groups[3].Value);
  end;
end;

procedure TDLMiscIndexIncludeDefinesTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('incdefines', ['tests\preprocess\fixtures\inc_defines\guard.inc', 'tests\preprocess\fixtures\inc_defines\viainc.pas',
    'tests\preprocess\fixtures\inc_defines\inlinedef.pas', 'tests\preprocess\fixtures\inc_defines\noinc.pas'], Src);
  FOut:= TFX.Index(Src, TPath.Combine(FWork, 'inc.sqlite'), FWork).Both;
end;

procedure TDLMiscIndexIncludeDefinesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscIndexIncludeDefinesTest.SanityAllIndexed;
begin
  var S, R, E: Integer;
  Assert.IsTrue(Stat('viainc.pas', S, R, E) and Stat('inlinedef.pas', S, R, E) and Stat('noinc.pas', S, R, E),
    'all three fixtures were indexed: ' + FOut);
end;

procedure TDLMiscIndexIncludeDefinesTest.ViaincParses;
begin
  var S, R, E: Integer;
  Assert.IsTrue(Stat('viainc.pas', S, R, E), 'viainc.pas indexed');
  Assert.AreEqual(0, E, 'viainc.pas errors (include DEFINE reached the unit)');
end;

procedure TDLMiscIndexIncludeDefinesTest.ViaincHasSymbols;
begin
  var S, R, E: Integer;
  Assert.IsTrue(Stat('viainc.pas', S, R, E), 'viainc.pas indexed');
  Assert.IsTrue(S >= 1, 'viainc.pas symbols: ' + IntToStr(S));
end;

procedure TDLMiscIndexIncludeDefinesTest.InlineDefControl;
begin
  var S, R, E: Integer;
  Assert.IsTrue(Stat('inlinedef.pas', S, R, E), 'inlinedef.pas indexed');
  Assert.IsTrue((E = 0) and (S >= 1), Format('inlinedef.pas errors=%d symbols=%d', [E, S]));
end;

procedure TDLMiscIndexIncludeDefinesTest.NoIncStillFails;
begin
  var S, R, E: Integer;
  Assert.IsTrue(Stat('noinc.pas', S, R, E), 'noinc.pas indexed');
  Assert.IsTrue((E >= 1) and (S = 0), Format('noinc.pas errors=%d symbols=%d', [E, S]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscIndexIncludeDefinesTest);

end.
