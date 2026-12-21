unit DLT.CR.LibraryTypeUsesOrderBind;

/// <summary>A receiver typed by a library type (TBitmap, TList) binds to the library member of the type that
/// Delphi's uses order picks: the LAST listed unit that declares the name wins, and a unit that is only in the
/// implementation uses is not visible for a name declared in the interface. B2 / B4 mirror B1 / B3, so no
/// fixed unit preference passes all of them.</summary>
/// <remarks>Twin of tests\callresolve\run_library_type_uses_order_bind.ps1 (8 checks -> 8 tests: the V check and
/// seven [TestCase] rows, same expectations, same four fixture units, written into the scratch folder like the
/// runner). Reads the platform library C:\Projects\.drag-lint\library-Win64-D13.sqlite (read only); a missing
/// library fails, it never skips. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_library_type_uses_order_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrLibraryTypeUsesOrderBindTest = class
  strict private
    FWork: string;
    FDb: string;
    function LineOfMarker(const pFile, pMarker: string): Integer;
  public
    /// <summary>Writes the four fixture units and indexes them against the platform library once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure FixtureIndexWasBuilt;
    /// <summary>Every call / member-access ref of the name on the marker line has the expected external target.</summary>
    /// <param name="pFile">Fixture unit file name.</param>
    /// <param name="pMarker">Marker comment at the end of the line.</param>
    /// <param name="pName">Ref name text.</param>
    /// <param name="pExt">Expected external_target.</param>
    [Test]
    [TestCase('B1 uA (Windows, Graphics) BBitmap.Free: System.TObject.Free', 'uA.pas,B1,Free,System.TObject.Free')]
    [TestCase('B5 uA BBitmap.Canvas: Vcl.Graphics.TBitmap.Canvas', 'uA.pas,B5,Canvas,Vcl.Graphics.TBitmap.Canvas')]
    [TestCase('B6 uA BBitmap.Canvas.Lock (chain head, pending step): Vcl.Graphics.TCustomCanvas.Lock', 'uA.pas,B5,Lock,Vcl.Graphics.TCustomCanvas.Lock')]
    [TestCase('G3 uA FPlain: TList (no generic args): System.Classes.TList.Add', 'uA.pas,G3,Add,System.Classes.TList.Add')]
    [TestCase('B2 uB (Graphics, Windows) B.bmWidth: Winapi.Windows.tagBITMAP.bmWidth', 'uB.pas,B2,bmWidth,Winapi.Windows.tagBITMAP.bmWidth')]
    [TestCase('B3 uC interface field FBmp (impl uses not visible): System.TObject.Free', 'uC.pas,B3,Free,System.TObject.Free')]
    [TestCase('B4 uC implementation local L: Winapi.Windows.tagBITMAP.bmWidth', 'uC.pas,B4,bmWidth,Winapi.Windows.tagBITMAP.bmWidth')]
    procedure ExternalTargetFollowsUsesOrder(const pFile, pMarker, pName, pExt: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';

  UNIT_A =
    'unit uA;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak +
    'uses' + sLineBreak + '  System.Classes, System.Generics.Collections, Winapi.Windows, Vcl.Graphics;' + sLineBreak + sLineBreak +
    'type' + sLineBreak + '  THost = class' + sLineBreak + '  public' + sLineBreak + '    FPlain: TList;' + sLineBreak +
    '    procedure Run;' + sLineBreak + '  end;' + sLineBreak + sLineBreak + 'implementation' + sLineBreak + sLineBreak +
    'procedure THost.Run;' + sLineBreak + 'var' + sLineBreak + '  BBitmap: TBitmap;' + sLineBreak + 'begin' + sLineBreak +
    '  FPlain.Add(nil); // G3' + sLineBreak + '  BBitmap.Free; // B1' + sLineBreak + '  BBitmap.Canvas.Lock; // B5' + sLineBreak +
    'end;' + sLineBreak + sLineBreak + 'end.' + sLineBreak;

  UNIT_B =
    'unit uB;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak +
    'uses' + sLineBreak + '  Vcl.Graphics, Winapi.Windows;' + sLineBreak + sLineBreak + 'procedure RunB;' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak + 'procedure RunB;' + sLineBreak + 'var' + sLineBreak + '  B: TBitmap;' + sLineBreak +
    'begin' + sLineBreak + '  B.bmWidth := 1; // B2' + sLineBreak + 'end;' + sLineBreak + sLineBreak + 'end.' + sLineBreak;

  UNIT_C =
    'unit uC;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak +
    'uses' + sLineBreak + '  Vcl.Graphics;' + sLineBreak + sLineBreak + 'type' + sLineBreak + '  TC = class' + sLineBreak +
    '  public' + sLineBreak + '    FBmp: TBitmap;' + sLineBreak + '    procedure Run;' + sLineBreak + '  end;' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak + 'uses' + sLineBreak + '  Winapi.Windows;' + sLineBreak + sLineBreak +
    'procedure TC.Run;' + sLineBreak + 'var' + sLineBreak + '  L: TBitmap;' + sLineBreak + 'begin' + sLineBreak +
    '  FBmp.Free; // B3' + sLineBreak + '  L.bmWidth := 1; // B4' + sLineBreak + 'end;' + sLineBreak + sLineBreak + 'end.' + sLineBreak;

  PROGRAM_APP =
    'program App;' + sLineBreak + sLineBreak + 'uses' + sLineBreak + '  uA in ''uA.pas'',' + sLineBreak +
    '  uB in ''uB.pas'',' + sLineBreak + '  uC in ''uC.pas'';' + sLineBreak + sLineBreak + 'begin' + sLineBreak + 'end.' + sLineBreak;

function TDLCrLibraryTypeUsesOrderBindTest.LineOfMarker(const pFile, pMarker: string): Integer;
begin
  Result:= -1;
  var Lines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FWork, pFile));
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].EndsWith('// ' + pMarker) then
      Exit(I + 1);
end;

procedure TDLCrLibraryTypeUsesOrderBindTest.SetupFixture;
begin
  Assert.IsTrue(TFile.Exists(LIBRARY_DB), 'FATAL: library not found: ' + LIBRARY_DB);
  FWork:= TDLWorkDir.New('libtypeuses');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uA.pas'), UNIT_A);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uB.pas'), UNIT_B);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uC.pas'), UNIT_C);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'App.dpr'), PROGRAM_APP);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', FDb, '--library-db', LIBRARY_DB], FWork);
end;

procedure TDLCrLibraryTypeUsesOrderBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrLibraryTypeUsesOrderBindTest.FixtureIndexWasBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'index db missing: ' + FDb);
end;

procedure TDLCrLibraryTypeUsesOrderBindTest.ExternalTargetFollowsUsesOrder(const pFile, pMarker, pName, pExt: string);
begin
  var Line: Integer:= LineOfMarker(pFile, pMarker);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.kind, r.external_target AS ext, r.receiver_text AS rcv FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind IN (''call'', ''member-access'') AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Line) +
    ' AND f.path LIKE ''%\' + pFile + '''');
  var Wrong: Integer:= 0;
  var Seen: string:= '';
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    if R.Cell(I, 'ext') <> pExt then Inc(Wrong);
    Seen:= Seen + ' [' + R.Cell(I, 'kind') + ' rcv=' + R.Cell(I, 'rcv') + ' ext=' + R.Cell(I, 'ext') + ']';
  end;
  Assert.IsTrue((R.RowCount >= 1) and (Wrong = 0), 'rows=' + IntToStr(R.RowCount) + Seen);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrLibraryTypeUsesOrderBindTest);

end.
