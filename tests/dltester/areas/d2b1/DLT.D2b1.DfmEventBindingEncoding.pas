unit DLT.D2b1.DfmEventBindingEncoding;

/// <summary>ExtractDfmEventBindings transcodes per the .dfm encoding: `document --unit` (dry run) prints
/// "Handles: btn(U-umlaut)ber.OnClick" for a method wired by a BOM-less Windows-1252 .dfm (E1) and by
/// a UTF-8+BOM .dfm (E2), and prints no Handles line for the same unit indexed without its .dfm (E3).</summary>
/// <remarks>Twin of tests\autotest\run_dfm_event_binding_encoding.ps1 (4 checks -> 4 tests: index built
/// plus E1-E3, same expectations; fixtures stay in tests\fixtures\dfm-nonascii). The document verb
/// runs in a SPAWNED engine (TFX.Document): the in-process verb caches across --db. Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_dfm_event_binding_encoding.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDfmEventEncodingTest = class
  strict private
    FWork: string;
    FIndexed: Boolean;
    FAnsiOut: string;
    FUtf8Out: string;
    FNoDfmOut: string;
    FWant: string;
  public
    /// <summary>Indexes both fixture sets and runs the three document calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>E1 ANSI .dfm: the Handles line carries the full non-ASCII object name.</summary>
    [Test] procedure E1AnsiDfmHandlesLine;
    /// <summary>E2 UTF-8/BOM .dfm (positive control): same Handles line.</summary>
    [Test] procedure E2Utf8DfmHandlesLine;
    /// <summary>E3 negative control: the unit without its .dfm gives no Handles line.</summary>
    [Test] procedure E3NoDfmNoHandlesLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir;

const
  U_UMLAUT = $00DC;  // the code point of the umlaut in the fixture's identifier

procedure TDLD2bDfmEventEncodingTest.SetupFixture;
begin
  FWant:= 'Handles: btn' + Char(U_UMLAUT) + 'ber.OnClick';
  var Src: string;
  FWork:= TFX.Stage('dfmevbind', ['tests\fixtures\dfm-nonascii\FormAnsi.pas', 'tests\fixtures\dfm-nonascii\FormAnsi.dfm',
    'tests\fixtures\dfm-nonascii\FormUtf8.pas', 'tests\fixtures\dfm-nonascii\FormUtf8.dfm'], Src);
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  TFX.Index(Src, Db, FWork);
  FIndexed:= TFile.Exists(Db);
  FAnsiOut:= TFX.Document(['document', '--unit', TPath.Combine(Src, 'FormAnsi.pas'), '--db', Db, '--output-encoding', 'utf8'], FWork).Both;
  FUtf8Out:= TFX.Document(['document', '--unit', TPath.Combine(Src, 'FormUtf8.pas'), '--db', Db, '--output-encoding', 'utf8'], FWork).Both;
  var Src2: string;
  var Work2: string:= TFX.Stage('dfmevbind2', ['tests\fixtures\dfm-nonascii\FormAnsi.pas'], Src2);
  try
    var Db2: string:= TPath.Combine(Work2, 'fx2.sqlite');
    TFX.Index(Src2, Db2, Work2);
    FNoDfmOut:= TFX.Document(['document', '--unit', TPath.Combine(Src2, 'FormAnsi.pas'), '--db', Db2, '--output-encoding', 'utf8'], Work2).Both;
  finally
    TDLWorkDir.Drop(Work2);
  end;
end;

procedure TDLD2bDfmEventEncodingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDfmEventEncodingTest.IndexBuilt;
begin
  Assert.IsTrue(FIndexed, 'index built the database');
end;

procedure TDLD2bDfmEventEncodingTest.E1AnsiDfmHandlesLine;
begin
  Assert.IsTrue(FAnsiOut.Contains(FWant), 'got: ' + FAnsiOut);
end;

procedure TDLD2bDfmEventEncodingTest.E2Utf8DfmHandlesLine;
begin
  Assert.IsTrue(FUtf8Out.Contains(FWant), 'got: ' + FUtf8Out);
end;

procedure TDLD2bDfmEventEncodingTest.E3NoDfmNoHandlesLine;
begin
  Assert.IsFalse(FNoDfmOut.Contains('Handles:'), 'got: ' + FNoDfmOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDfmEventEncodingTest);

end.
