unit DLT.T2a1.AnsiIdentifierStored;

/// <summary>Identifiers written in a Windows-1252 source file (o-umlaut, sharp s, a-umlaut) are stored in the index as
/// UTF-8 of the same letters, never as a replacement character or a literal question mark.</summary>
/// <remarks>Twin of tests\autotest\run_ansi_identifier_stored.ps1 (5 checks -> 5 tests, same expectations; the fixture
/// is written byte-wise through code page 1252, so this unit itself stays 7-bit ASCII). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_ansi_identifier_stored.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AnsiIdentifierStoredTest = class
  strict private
    FWork: string;
    FDb: string;
    FHexes: TArray<string>;
  public
    /// <summary>Writes the cp1252 fixture, indexes it and reads the stored names back as hex.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>V2 POSITIVE CONTROL the ASCII symbol PlainName is stored.</summary>
    [Test] procedure ControlPlainNameStored;
    /// <summary>C16.4 Gr(o-umlaut)(sharp s)e is stored as UTF-8.</summary>
    [Test] procedure GroesseStoredAsUtf8;
    /// <summary>C16.4 Z(a-umlaut)hler is stored as UTF-8.</summary>
    [Test] procedure ZaehlerStoredAsUtf8;
    /// <summary>C16.4 no replacement character or literal ? in any stored name.</summary>
    [Test] procedure NoReplacementCharacter;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

procedure TDLT2a1AnsiIdentifierStoredTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1ansi');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  var Oe: string:= Char($F6);  // dl:ok magic-literal@d5de -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
  var Ss: string:= Char($DF);  // dl:ok magic-literal@4ebd -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
  var Ae: string:= Char($E4);  // dl:ok magic-literal@67e0 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
  var Txt: string:= 'unit uAnsi;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TKlasse = class'#13#10'  public'#13#10'    procedure Gr' + Oe + Ss + 'e;'#13#10 +
    '    function Z' + Ae + 'hler: Integer;'#13#10'    procedure PlainName;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure TKlasse.Gr' + Oe + Ss + 'e;'#13#10'begin'#13#10'end;'#13#10#13#10'function TKlasse.Z' + Ae + 'hler: Integer;'#13#10'begin'#13#10'  Result := 1;'#13#10'end;'#13#10#13#10 +
    'procedure TKlasse.PlainName;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  TFile.WriteAllBytes(TPath.Combine(Src, 'uAnsi.pas'), TEncoding.GetEncoding(1252).GetBytes(Txt));  // dl:ok large-magic-number@79c4, magic-literal@79c4 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
  FDb:= TPath.Combine(FWork, 'a.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb], FWork);
  FHexes:= nil;
  if TFile.Exists(FDb) then
  begin
    var R:= TFX.Sql(FDb, FWork, 'select name, hex(name) as h from symbols where name in (''PlainName'') or name like ''Gr%e'' or name like ''Z%hler''');
    for var I: Integer:= 0 to R.RowCount - 1 do
      FHexes:= FHexes + [R.Cell(I, 'h')];
  end;
end;

procedure TDLT2a1AnsiIdentifierStoredTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AnsiIdentifierStoredTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'V the fixture index was built');
end;

procedure TDLT2a1AnsiIdentifierStoredTest.ControlPlainNameStored;
begin
  Assert.IsTrue(TFX.Show(FHexes).Contains('506C61696E4E616D65'), 'V2 POSITIVE CONTROL the ASCII symbol PlainName is stored; ' + TFX.Show(FHexes));
end;

procedure TDLT2a1AnsiIdentifierStoredTest.GroesseStoredAsUtf8;
begin
  Assert.IsTrue(TFX.Show(FHexes).Contains('4772C3B6C39F65'), 'C16.4 Gr+o-umlaut+sharp-s+e is stored as UTF-8 of the same letters; ' + TFX.Show(FHexes));
end;

procedure TDLT2a1AnsiIdentifierStoredTest.ZaehlerStoredAsUtf8;
begin
  Assert.IsTrue(TFX.Show(FHexes).Contains('5AC3A4686C6572'), 'C16.4 Z+a-umlaut+hler is stored as UTF-8 of the same letters; ' + TFX.Show(FHexes));
end;

procedure TDLT2a1AnsiIdentifierStoredTest.NoReplacementCharacter;
begin
  var Bad: Integer:= 0;
  for var H: string in FHexes do
    if TRegEx.IsMatch(H, '^(..)*3F(..)*$') or TRegEx.IsMatch(H, '^(..)*EFBFBD', [roIgnoreCase]) then
      Inc(Bad);
  Assert.IsTrue((Length(FHexes) > 0) and (Bad = 0), 'C16.4 no replacement character (EFBFBD) or literal ? in any stored name; ' + TFX.Show(FHexes));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AnsiIdentifierStoredTest);

end.
