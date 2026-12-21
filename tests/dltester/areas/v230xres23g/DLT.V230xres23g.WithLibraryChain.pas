unit DLT.V230xres23g.WithLibraryChain;

/// <summary>2.3 row XRES23G. A bare name inside `with T do` whose deciding layer T is typed by a LIBRARY chain
/// (`with pForm.Canvas.Font do Size:= 2`, `with FList do Add('x')`, `with pForm do with Canvas.Pen do Width:= 4`)
/// binds that library type's member through the library oracle; a with target that is a library FUNCTION
/// (`with Printer do`, `with Printer.Canvas do`) is typed by the function's result, so the names under it are
/// decided: the target's member wins over a same-named local (`Handle`), a name the type lacks reaches the local
/// (`It.Touch`, `R.Left`).</summary>
/// <remarks>Fixture tests\fixtures\v230xres23g-lib (project index with the platform library DB, read only).
/// Written rule: a bare read or write binds only a VALUE member (property / field) of the layer's type; a bare
/// call binds the routine (or the event property, late-bound, as rung 5 does). Controls (green before and after):
/// C1 C2 C3. Negatives (unbound before and after): N1 an unknown chain step, N2 a member the type lacks, N3 a with
/// target shape the resolver does not read (`Info^.bmiHeader`). Category v230xres23g.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Bare members under with targets typed by a library chain (2.3 row XRES23G).</summary>
  [TestFixture]
  [Category('v230xres23g')]
  TDLV230xres23gTest = class
  strict private
    FWork: string;
    FDb: string;
    FSetupError: string;
    function Site(pLine: Integer; const pName, pKind: string): string;
    function Sym(pLine: Integer; const pName, pKind: string): string;
  public
    /// <summary>Indexes the fixture into a scratch DB with the platform library DB (read only).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>G1 `with pForm.Canvas.Font do Size:= 2`: the write binds Vcl.Graphics.TFont.Size.</summary>
    [Test] procedure G1WriteUnderChainTarget;
    /// <summary>G2 `with pForm.Font do Name:= 'Arial'`: the write binds Vcl.Graphics.TFont.Name.</summary>
    [Test] procedure G2WriteUnderOneStepChain;
    /// <summary>G3 `with FList do Add('x')` (a TStringList field): the call binds TStringList.Add.</summary>
    [Test] procedure G3CallUnderLibraryTypedField;
    /// <summary>G4 `with pForm do Canvas.Lock`: the read `Canvas` binds Vcl.Forms.TCustomForm.Canvas.</summary>
    [Test] procedure G4ReadUnderLibraryTypedParam;
    /// <summary>G5 `with pForm do with Canvas.Pen do Width:= 4`: the write binds Vcl.Graphics.TPen.Width.</summary>
    [Test] procedure G5WriteUnderNestedChainTarget;
    /// <summary>G6 `with Printer do with Canvas do R.Left:= Handle`: Canvas binds TPrinter.Canvas, Handle binds
    /// TCanvas.Handle (never the local Handle), R reaches the local and Left binds TRect.Left.</summary>
    [Test] procedure G6LibraryFunctionTarget;
    /// <summary>G7 `with pForm do with Printer.Canvas do It.Touch`: It reaches the local, Touch certain.</summary>
    [Test] procedure G7LocalBehindLibraryFunctionChain;
    /// <summary>N1 NEGATIVE `with pForm.NoSuchProp do Caption:= ''`: an unknown step leaves Caption unbound.</summary>
    [Test] procedure N1UnknownChainStaysDeclined;
    /// <summary>N2 NEGATIVE `with pForm.Canvas.Font do NoSuchMember:= 3`: unbound.</summary>
    [Test] procedure N2MemberTheTypeLacksStaysUnbound;
    /// <summary>N3 NEGATIVE `with Info^.bmiHeader do R.Top:= biWidth`: an unread target shape keeps every bare
    /// name undecided.</summary>
    [Test] procedure N3UnreadTargetShapeStaysDeclined;
    /// <summary>C1 CONTROL `with pForm do It.Touch`: certain.</summary>
    [Test] procedure C1LocalBehindLibraryParamBinds;
    /// <summary>C2 CONTROL `with pForm do Canvas.Lock`: Lock binds Vcl.Graphics.TCustomCanvas.Lock.</summary>
    [Test] procedure C2ReceiverStepBinds;
    /// <summary>C3 CONTROL `with pForm.Canvas.Font do`: the chain step Font binds Vcl.Graphics.TCanvas.Font.</summary>
    [Test] procedure C3ChainStepBinds;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 XRES23G: the platform library DB lives at this fixed machine path (as v230xres23d); read only
  MSG_LEN = 900;
  UNIT_CASES = 'XrgCases.pas';
  LINE_SIZE = 40;
  LINE_NAME = 41;
  LINE_ADD = 42;
  LINE_LOCK = 43;
  LINE_PEN = 44;
  LINE_PRINTER = 45;
  LINE_PRINTER_CHAIN = 46;
  LINE_NOSUCHPROP = 47;
  LINE_NOSUCHMEMBER = 48;
  LINE_DEREF = 49;
  LINE_CONTROL = 50;
  KIND_CALL = 'call';
  KIND_MEMBER = 'member-access';
  KIND_READ = 'read';
  KIND_WRITE = 'write';
  NO_EDGE = '|-|-';
  UNBOUND = '-' + NO_EDGE;
  TOUCH = '-|certain|XrgCases.TXrgItem.Touch';

{ external target|edge confidence|edge target qname -- or '<n refs>' when the site is not unique. }
function TDLV230xres23gTest.Site(pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(r.external_target,''-'') AS et, COALESCE(ce.confidence,''-'') AS c, ' +
    'COALESCE(t.qualified_name,''-'') AS tq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id=r.id LEFT JOIN symbols t ON t.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + UNIT_CASES + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'et') + '|' + R.Cell(0, 'c') + '|' + R.Cell(0, 'tq');
end;

{ refs.symbol_id's qualified name, or '-'; '<n refs>' when the site is not unique. }
function TDLV230xres23gTest.Sym(pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(s.qualified_name,''-'') AS sq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN symbols s ON s.id=r.symbol_id ' +
    'WHERE f.path LIKE ''%\' + UNIT_CASES + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'sq');
end;

procedure TDLV230xres23gTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23g');
  FDb:= TPath.Combine(FWork, 'xrg.sqlite');
  var Ix: TDLRunResult:= TDLEngine.Run(['index', '--project', TDLPaths.Repo('tests\fixtures\v230xres23g-lib\XrgLib.dpr'),
    '--db', FDb, '--library-db', LIBRARY_DB], FWork);
  if not TFile.Exists(FDb) then
    FSetupError:= 'library index made no db: ' + Copy(Ix.StdOut + Ix.StdErr, 1, MSG_LEN);
end;

procedure TDLV230xres23gTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xres23gTest.G1WriteUnderChainTarget;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Vcl.Graphics.TFont.Size' + NO_EDGE, Site(LINE_SIZE, 'Size', KIND_WRITE), 'Size');
end;

procedure TDLV230xres23gTest.G2WriteUnderOneStepChain;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Vcl.Graphics.TFont.Name' + NO_EDGE, Site(LINE_NAME, 'Name', KIND_WRITE), 'Name');
end;

procedure TDLV230xres23gTest.G3CallUnderLibraryTypedField;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('System.Classes.TStringList.Add' + NO_EDGE, Site(LINE_ADD, 'Add', KIND_CALL), 'Add');
end;

procedure TDLV230xres23gTest.G4ReadUnderLibraryTypedParam;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Vcl.Forms.TCustomForm.Canvas' + NO_EDGE, Site(LINE_LOCK, 'Canvas', KIND_READ), 'Canvas');
end;

procedure TDLV230xres23gTest.G5WriteUnderNestedChainTarget;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Vcl.Graphics.TPen.Width' + NO_EDGE, Site(LINE_PEN, 'Width', KIND_WRITE), 'Width');
end;

procedure TDLV230xres23gTest.G6LibraryFunctionTarget;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Vcl.Printers.TPrinter.Canvas' + NO_EDGE, Site(LINE_PRINTER, 'Canvas', KIND_READ), 'Canvas');
  Assert.AreEqual('Vcl.Graphics.TCanvas.Handle' + NO_EDGE, Site(LINE_PRINTER, 'Handle', KIND_READ), 'Handle');
  Assert.AreEqual('-', Sym(LINE_PRINTER, 'Handle', KIND_READ), 'Handle is never the local');
  Assert.AreEqual('XrgCases.TXrgHost.Run.R', Sym(LINE_PRINTER, 'R', KIND_READ), 'R');
  Assert.AreEqual('System.Types.TRect.Left' + NO_EDGE, Site(LINE_PRINTER, 'Left', KIND_MEMBER), 'Left');
end;

procedure TDLV230xres23gTest.G7LocalBehindLibraryFunctionChain;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(TOUCH, Site(LINE_PRINTER_CHAIN, 'Touch', KIND_CALL), 'Touch');
end;

procedure TDLV230xres23gTest.N1UnknownChainStaysDeclined;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(LINE_NOSUCHPROP, 'Caption', KIND_WRITE), 'Caption');
end;

procedure TDLV230xres23gTest.N2MemberTheTypeLacksStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(LINE_NOSUCHMEMBER, 'NoSuchMember', KIND_WRITE), 'NoSuchMember');
end;

procedure TDLV230xres23gTest.N3UnreadTargetShapeStaysDeclined;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(LINE_DEREF, 'biWidth', KIND_READ), 'biWidth');
  Assert.AreEqual(UNBOUND, Site(LINE_DEREF, 'Top', KIND_MEMBER), 'Top');
end;

procedure TDLV230xres23gTest.C1LocalBehindLibraryParamBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(TOUCH, Site(LINE_CONTROL, 'Touch', KIND_CALL), 'Touch');
end;

procedure TDLV230xres23gTest.C2ReceiverStepBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Vcl.Graphics.TCustomCanvas.Lock' + NO_EDGE, Site(LINE_LOCK, 'Lock', KIND_CALL), 'Lock');
end;

procedure TDLV230xres23gTest.C3ChainStepBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Vcl.Graphics.TCanvas.Font' + NO_EDGE, Site(LINE_SIZE, 'Font', KIND_MEMBER), 'Font');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23gTest);

end.
