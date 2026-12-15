unit DLT.T4e10.V167Tt2;

/// <summary>Twin of run_v167_TT2.ps1: lane TT-2 (1.67), grid COLUMNS for the fields of a dataset HOME (data, calculated, internal calculated, lookup and aggregate fields of a dataset with no Firebird table, stored under TABLE_NAME '@Form.Dataset'). Fixture tests\fixtures\tt-r2 copied into scratch folders; checks G1-G13 on `repo read-dfm / read-grid / write-grid / check`, the written DFM bytes, the DFM text reader, and a DevExpress form that is compiled and LOADED (Tt2Load.dpr).</summary>
/// <remarks>ENGDCC: G7f (DfmLoadCheck.exe) and G7g (Tt2Load.dpr with the DevExpress library path) compile through TT4e10.GatedBat (one TT4eDcc.Slot each); rsvars missing -> G7f / G7g / G7h / G7i pass as SKIP. The runner's -SkipCompile switch is not twinned. 25 checks -> 25 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_TT2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V167Tt2Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10Tt2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e10.Common,
  DLT.T4e10.Tt;

const
  CASE_IDS: array[0..24] of string = ('G1', 'G2', 'G12', 'G13', 'G3a', 'G3b', 'G3c', 'G4', 'G5', 'G6', 'G7a', 'G7b', 'G7c', 'G7d', 'G7e',
    'G7f', 'G7g', 'G7h', 'G7i', 'G8a', 'G8b', 'G9', 'G10', 'G11a', 'G11b');
  DS_HOME = '@frmTt2.memX';
  DX_LIB = 'C:\Program Files (x86)\DevExpress\VCL\Library\RS37\Win64';  // dl:ok hardcoded-absolute-path@9d3d -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written

function Ids: TArray<string>;
begin
  Result:= [];
  for var S: string in CASE_IDS do
    Result:= Result + [S];
end;

procedure TDLT4e10V167Tt2Test.SetupFixture;  // dl:ok cyclomatic-complexity@15ec, duplicate-code@5ec8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner; REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10tt2');
  var Mine: TArray<string>:= Ids;
  var Sw: string:= '';
  try
    try
      var Forms: TFunc<string, string>:=
        function(pName: string): string
        begin
          Fx.CopyFixture('tests\fixtures\tt-r2', pName);
          Result:= Fx.P(pName);
        end;
      var NewRepo: TFunc<string, string, string>:=
        function(pDir, pName: string): string
        begin
          Result:= TPath.Combine(pDir, pName + '.dlrepo');
          TTt.Eng(Fx, ['repo', 'init', '--repo', Result]);
        end;
      var ReadDfm: TTtRead:=
        function(const pRepo, pDfm: string; const pMore: array of string): TTtRes
        begin
          Result:= TTt.Eng(Fx, TTt.Cat(['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'dfm-to-repo'], pMore));
        end;
      var ReadGrid: TTtRead:=
        function(const pRepo, pDfm: string; const pMore: array of string): TTtRes
        begin
          Result:= TTt.Eng(Fx, TTt.Cat(['repo', 'read-grid', '--repo', pRepo, '--dfm', pDfm], pMore));
        end;
      var WriteGrid: TTtView:=
        function(const pRepo, pDfm, pView: string; const pMore: array of string): TTtRes
        begin
          Result:= TTt.Eng(Fx, TTt.Cat(['repo', 'write-grid', '--repo', pRepo, '--dfm', pDfm, '--to', pView], pMore));
        end;
      var Has: TFunc<TTtRes, string, Boolean>:=
        function(pR: TTtRes; pText: string): Boolean
        begin
          Result:= pR.Out.Contains(pText);
        end;
      var Compiles: Boolean:= TT4eDcc.Available;

      // ---- read-dfm: the grid rows of a view on a home ----
      var F1: string:= Forms('f1');
      var Dfm: string:= TPath.Combine(F1, 'uTt2.dfm');
      var X: string:= NewRepo(F1, 'x');
      var R: TTtRes:= ReadDfm(X, Dfm, []);
      var G1Ok: Integer:= 0;
      var G1Txt: string:= '';
      for var C: string in ['tvXNAME', 'tvXTOTAL', 'tvXUNITNAME'] do
      begin
        var L: string:= TTt.Line(R.Out, 'insert DL_GRID_COLUMNS frmTt2|tvX|' + C + ':');
        G1Txt:= G1Txt + L + #10;
        if C4Rx(L, '-> TABLE_NAME=' + TRegEx.Escape(DS_HOME) + '; FIELD_NAME=\w+; COLUMN_INDEX=\d') then
          Inc(G1Ok);
      end;
      FRec.Add('G1', Has(R, 'memX (TFDMemTable) -> HOME ' + DS_HOME) and (G1Ok = 3), G1Txt + '---' + #10 + R.Out);  // dl:ok magic-literal@e746 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      var G2: string:= TTt.Line(R.Out, 'insert DL_GRID_COLUMNS frmTt2|tvQry|tvQryQTY:');
      FRec.Add('G2', G2 = 'insert DL_GRID_COLUMNS frmTt2|tvQry|tvQryQTY:  -> TABLE_NAME=ITEMS; FIELD_NAME=QTY; COLUMN_INDEX=0', '[' + G2 + ']');
      var G12: string:= TTt.Line(R.Out, 'insert DL_GRID_COLUMNS frmTt2|tvL|tvLQTY:');
      FRec.Add('G12', Has(R, 'memL (TFDMemTable) -> ITEMS (via CopyDataSet qryItems)')
        and (G12 = 'insert DL_GRID_COLUMNS frmTt2|tvL|tvLQTY:  -> TABLE_NAME=ITEMS; FIELD_NAME=QTY; COLUMN_INDEX=0'), '[' + G12 + ']' + #10 + R.Out);
      var H13: string:= TTt.Line(R.Out, 'insert DL_FIELDS_INFO @frmTt2.memX|NAME:');
      var Q13: string:= TTt.Line(R.Out, 'insert DL_FIELDS_INFO ITEMS|QTY:');
      // 1.69 TT-GRID-EVENTS: the event code of a home column is stored too (was: a "not stored yet" warning)
      FRec.Add('G13', not Has(R, 'tvXNAME.OnGetDisplayText = tvXNAMEGetDisplayText: not stored') and C4Rx(H13, 'GRID_DISPLAYTEXT_BODY=')
        and C4Rx(Q13, 'GRID_DISPLAYTEXT_BODY='),
        '[' + H13 + ']' + #10 + '[' + Q13 + ']' + #10 + R.Out);
      var A: TTtRes:= ReadDfm(X, Dfm, ['--apply']);

      // ---- read-grid ----
      var Rg: TTtRes:= ReadGrid(X, Dfm, []);
      FRec.Add('G3a', (Rg.Code = 0) and Has(Rg, 'view tvX (TcxGridDBTableView) dataset memX -> ' + DS_HOME + ': 3 columns')
        and not C4Rx(Rg.Out, '(?m)^  \[\d\] tvX\w+ field \w+ \(unbound'), Rg.Out);
      FRec.Add('G3b', (A.Code = 0) and not C4Rx(Rg.Out, 'DL_GRID_COLUMNS frmTt2\|\w+\|\w+ TABLE_NAME'), Rg.Out);
      var Ra: TTtRes:= ReadGrid(X, Dfm, ['--apply']);
      var R2: TTtRes:= ReadGrid(X, Dfm, []);
      FRec.Add('G3c', (Ra.Code = 0) and Has(R2, 'direction dfm-to-repo, 0 changes'), Ra.Out + #10 + '---' + #10 + R2.Out);

      // ---- write-grid: the table of a view on a home ----
      var W4: TTtRes:= WriteGrid(X, Dfm, 'tvNew', []);
      var Kinds: Integer:= 0;
      for var N: string in ['NAME', 'QTY', 'UNITID', 'TOTAL (calculated)', 'DOUBLED (internal calculated)', 'UNITNAME (lookup)', 'SUMQ (aggregate)'] do
        if Has(W4, 'insert uTt2.dfm tvNew' + N.Split([' '])[0] + ':  -> TcxGridDBColumn ' + N) then
          Inc(Kinds);
      FRec.Add('G4', (W4.Code = 0) and Has(W4, 'write-grid ' + DS_HOME + ' -> tvNew (TcxGridDBTableView) in uTt2.dfm: 7 changes, 0 blocked')
        and (Kinds = 7) and Has(W4, 'NOTE: an aggregate field'), 'exit=' + W4.Code.ToString + #10 + W4.Out);  // dl:ok magic-literal@0f9d -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      var W5: TTtRes:= WriteGrid(X, Dfm, 'DBGrid1', []);
      FRec.Add('G5', (W5.Code = 0) and Has(W5, 'write-grid ' + DS_HOME + ' -> DBGrid1 (TDBGrid) in uTt2.dfm: 7 changes, 0 blocked')
        and Has(W5, 'insert uTt2.dfm DBGrid1 Columns[3]:  -> TOTAL (calculated)'), 'exit=' + W5.Code.ToString + #10 + W5.Out);
      var W6: TTtRes:= WriteGrid(X, Dfm, 'tvQry2', []);
      FRec.Add('G6', (W6.Code = 0) and Has(W6, 'write-grid ITEMS -> tvQry2 (TcxGridDBTableView) in uTt2.dfm: 2 changes, 0 blocked')
        and Has(W6, 'insert uTt2.dfm tvQry2ID:  -> TcxGridDBColumn ID'), 'exit=' + W6.Code.ToString + #10 + W6.Out);

      // ---- write-grid --apply: the bytes, the load, the compile ----
      var W: string:= Forms('w');
      var Dw: string:= TPath.Combine(W, 'uTt2.dfm');
      var Pw: string:= TPath.Combine(W, 'uTt2.pas');
      var OkApply: Integer:= 0;
      var ApplyTxt: string:= '';
      for var V: string in ['tvNew', 'DBGrid1', 'tvQry2'] do
      begin
        var Ap: TTtRes:= WriteGrid(X, Dw, V, ['--apply']);
        ApplyTxt:= ApplyTxt + 'exit=' + Ap.Code.ToString + ' ' + Ap.Out + #10 + '---' + #10;
        if (Ap.Code = 0) and C4Rx(Ap.Out, 'applied [1-9]\d*, written') then
          Inc(OkApply);
      end;
      var Tw: string:= TTt.Txt(Dw);
      var Tu: string:= TTt.Txt(Pw);
      var BTotal: string:= TTt.BlockOf(Tw, 'tvNewTOTAL');
      var BName: string:= TTt.BlockOf(Tw, 'tvNewNAME');
      var BUnit: string:= TTt.BlockOf(Tw, 'tvNewUNITNAME');
      var Ro: Integer:= 0;
      for var N: string in ['TOTAL', 'DOUBLED', 'SUMQ'] do
        if TTt.BlockOf(Tw, 'tvNew' + N).Contains('Options.Editing = False') and TTt.ItemOf(Tw, N).Contains('ReadOnly = True') then
          Inc(Ro);
      FRec.Add('G7a', OkApply = 3, ApplyTxt);  // dl:ok magic-literal@3977 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add('G7b', BTotal.Contains('DataBinding.FieldName = ''TOTAL''') and (Ro = 3), BTotal + #10 + '---' + #10 + Tw);  // dl:ok magic-literal@c5f0 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FRec.Add('G7c', BName.Contains('Caption = ''Tool name''') and not BName.Contains('Options.Editing') and (BUnit <> '')
        and not BUnit.Contains('PropertiesClassName'), BName + #10 + BUnit);
      FRec.Add('G7d', Tu.Contains('tvNewTOTAL: TcxGridDBColumn;') and Tu.Contains('tvNewSUMQ: TcxGridDBColumn;') and Tu.Contains('tvQry2ID: TcxGridDBColumn;'), Tu);
      var Hi: Boolean:= False;
      for var B: Byte in TFile.ReadAllBytes(Dw) + TFile.ReadAllBytes(Pw) do
        if B > 127 then  // dl:ok magic-literal@caf6, large-magic-number@caf6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
          Hi:= True;
      FRec.Add('G7e', not Hi);
      if Compiles then
      begin
        var Lf: string:= TTt.DfmFails(TTt.BuildChecker(Fx), [Dw]);
        FRec.Add('G7f', Lf = '', Lf);
        TDirectory.CreateDirectory(TPath.Combine(W, 'dcu'));
        var Cl: string:= TT4e10.GatedBat(W, 'c.bat', ['cd /D "' + W + '"',
          'dcc64 -B -Q -NUdcu -E. "-U' + DX_LIB + '" -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl Tt2Load.dpr']).StdOut;
        var Ld: string;
        if C4Rx(Cl, 'BUILD_EXITCODE=0') then  // dl:ok ifthen-to-if-expression@1295 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner IfThen shape one-to-one
          Ld:= TDLProcess.Run(TPath.Combine(W, 'Tt2Load.exe'), [], W).Both.Replace(#13#10, #10).TrimRight([#10])
        else
          Ld:= 'BUILD FAILED ' + TT4e10.Tail(Cl, 3);  // dl:ok magic-literal@6413 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
        FRec.Add('G7g', C4Rx(Ld, 'LOADED\r?$'), Ld);
        var Order: string:= '';
        for var M: TMatch in TRegEx.Matches(Ld, '^  tvNew(\w+)\|TcxGridDBColumn\|(\w+)\|', [roMultiLine]) do
          Order:= Order + (if Order = '' then '' else ',') + M.Groups[2].Value;
        FRec.Add('G7h', C4Rx(Ld, '(?m)^tvNew\|TcxGridDBTableView\|items=7\r?$') and (Order = 'NAME,QTY,UNITID,TOTAL,DOUBLED,UNITNAME,SUMQ')
          and C4Rx(Ld, '(?m)^  tvNewTOTAL\|TcxGridDBColumn\|TOTAL\|caption=Total\|width=\d+\|editor=\|editing=FALSE\|published=TRUE\r?$')
          and C4Rx(Ld, '(?m)^  tvNewNAME\|TcxGridDBColumn\|NAME\|caption=Tool name\|width=\d+\|editor=\|editing=TRUE\|published=TRUE\r?$'), Ld);
        FRec.Add('G7i', C4Rx(Ld, '(?m)^DBGrid1\|TDBGrid\|columns=7\|state=customized\r?$')  // dl:ok boolean-expression-complexity@cd33 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
          and C4Rx(Ld, '(?m)^  3\|TOTAL\|caption=Total\|width=\d+\|readonly=TRUE\r?$')
          and C4Rx(Ld, '(?m)^  0\|NAME\|caption=Tool name\|width=\d+\|readonly=FALSE\r?$')
          and C4Rx(Ld, '(?m)^tvQry2\|TcxGridDBTableView\|items=2\r?$') and C4Rx(Ld, '(?m)^tvQry\|TcxGridDBTableView\|items=1\r?$')
          and C4Rx(Ld, '(?m)^tvX\|TcxGridDBTableView\|items=3\r?$'), Ld);
      end
      else
        for var S: string in ['G7f', 'G7g', 'G7h', 'G7i'] do
          FRec.Add(S, True, 'SKIP: no rsvars');
      var W8: TTtRes:= WriteGrid(X, Dw, 'tvNew', []);
      var G8: TTtRes:= ReadGrid(X, Dw, ['--from', 'tvNew']);
      FRec.Add('G8a', (W8.Code = 0) and Has(W8, '0 changes, 0 blocked'), W8.Out);
      FRec.Add('G8b', (G8.Code = 0) and Has(G8, 'view tvNew (TcxGridDBTableView) dataset memX -> ' + DS_HOME + ': 7 columns')
        and not C4Rx(G8.Out, '\(unbound'), G8.Out);
      ReadGrid(X, Dw, ['--apply']);
      var Ck: TTtRes:= TTt.Eng(Fx, ['repo', 'check', '--repo', X]);
      FRec.Add('G9', C4Rx(Ck.Out, 'check: (clean|\d+ findings)') and not C4Rx(Ck.Out, 'grid frmTt2'), 'exit=' + Ck.Code.ToString + #10 + Ck.Out);

      // ---- controls ----
      var S8: string:= TPath.Combine(F1, 's8.dlrepo');
      var Rs: TTtRes:= TTt.Schema8(Fx, NewRepo(F1, 'e9'), S8);
      ReadDfm(S8, Dfm, ['--apply']);
      var W10: TTtRes:= WriteGrid(S8, Dfm, 'tvNew', []);
      FRec.Add('G10', (Rs.Code = 0) and (W10.Code = 2) and Has(W10, 'the table of tvNew is not known'), 'exit=' + W10.Code.ToString + #10 + W10.Out);
      var W11: TTtRes:= WriteGrid(X, Dfm, 'tvNew', ['--table', 'ITEMS']);
      FRec.Add('G11a', (W11.Code = 0) and Has(W11, 'write-grid ITEMS -> tvNew (TcxGridDBTableView) in uTt2.dfm: 2 changes'), W11.Out);
      var W12: TTtRes:= WriteGrid(X, Dfm, 'tvX', []);
      FRec.Add('G11b', (W12.Code = 0) and Has(W12, 'write-grid ' + DS_HOME + ' -> tvX (TcxGridDBTableView) in uTt2.dfm: 4 changes, 0 blocked'), W12.Out);
    except
      on Ex: Exception do
        Sw:= Ex.ClassName + ': ' + Ex.Message;
    end;
  finally
    Fx.Free;
  end;
  if Sw <> '' then
    TT4e10.NotReached(FRec, Mine, FRec.Count, Sw);
end;

procedure TDLT4e10V167Tt2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V167Tt2Test.TT4e10Tt2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10Tt2Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V167Tt2Test);

end.
