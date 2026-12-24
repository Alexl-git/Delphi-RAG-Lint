unit DLT.T2i1.V155Gridcol;

/// <summary>`repo write-dfm`, 1.55 lane GRIDCOL (owner ruling Q3(1) NO, spec docs\superpowers\specs\2026-11-26-dfmwrite2-design.md section Q3(1)): a graphical row (FIELD_KIND 10) whose grid column the form lacks becomes a TcxGridDBColumn in the view DL_GRID_COLUMNS names, else in the only view that shows the dataset; its GRID_* bodies become handlers; every such change is unchecked, so --apply never writes it and only a --select file does.</summary>
/// <remarks>Twin of the retired tests\autotest\run_v155_GRIDCOL.ps1 (28 checks, one test per check, same ids as the runner prints; the three G8 checks named from the case table carry the expanded name). The runs happen once, in the fixture set-up, on scratch copies of tests\fixtures\fieldrepo\dfmwrite; G5 compiles and runs the form (compiler gate, EurekaLog build of the tester).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v155_GRIDCOL.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1V155GridcolTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FSrc: string;
    FY: string;
    FDfm: string;
    FSel: string;
    procedure Ck(const pId: string; pOk: Boolean; const pDetail: string = '');
    function Eng(const pArgs: array of string): TC4Res;
    function Wd(const pMore: array of string; const pDfm: string): TC4Res;
    class procedure PutSel(const pFile: string; const pR: TC4Res; const pIds: array of string); static;
    function NewForms(const pName: string): string;
    function BuildForm(const pDir: string): string;
    procedure MakeRepo;
    procedure PartPlanApply(const pForms: string);
    procedure PartRefusals;
    procedure PartBde;
  public
    /// <summary>Runs the whole runner logic once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure I1V155GridcolCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e3.Common,
  DLT.T2i1.Common;

const
  LF = #10;
  CRLF = #13#10;
  Policies: array[0..2, 0..2] of string = (
    ('full', 'full', '\(unchecked\)'),
    ('readonly', 'readonly', 'BLOCKED: BDE dataset: read only \(project policy\)'),
    ('none', 'none', 'BLOCKED: BDE not allowed in this project'));
  ColImgPat = 'insert uAllKinds\.dfm GridViewIMG:  -> TcxGridDBColumn; GridView index 2; Caption = ''Picture''; DataBinding\.FieldName = ''IMG''\n  \(unchecked\)';
  EvTextPat = 'insert uAllKinds\.dfm GridViewIMG OnGetDisplayText:  -> GridViewIMGGetDisplayText\n  \(unchecked\)';
  EvDrawPat = 'insert uAllKinds\.dfm GridViewIMG OnCustomDrawCell:  -> GridViewIMGCustomDrawCell\n  \(unchecked\)';
  ColPicPat = 'insert uAllKinds\.dfm colPic:  -> TcxGridDBColumn; GridView index 0; DataBinding\.FieldName = ''PIC''\n  \(unchecked\)';
  MaxErrLines = 3;

var
  GL1: TEncoding;

// PowerShell -match: case-insensitive.
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function Text(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(pFile, GL1);
end;

procedure Put(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText.Replace(CRLF, LF).Replace(LF, CRLF), GL1);
end;

function IdOf(const pR: TC4Res; const pPattern: string): string;
begin
  var Mt: TMatch:= TRegEx.Match(pR.Out, '(?m)^\[(\d+)\] ' + pPattern, [roIgnoreCase]);
  Result:= '';
  if Mt.Success then
  begin
    Result:= Mt.Groups[1].Value;
  end;
end;

function PlanOf(const pR: TC4Res): string;
begin
  var Mt: TMatch:= TRegEx.Match(pR.Out, '(?m)^# plan ([0-9a-f]{16})$', [roIgnoreCase]);
  Result:= 'none';
  if Mt.Success then
  begin
    Result:= Mt.Groups[1].Value;
  end;
end;

// One record of a backup section: the header line and the lines up to the next record.
function RecordOf(const pText, pHead: string): string;
begin
  var I: Integer:= pText.IndexOf(pHead);
  if I < 0 then
  begin
    raise EInvalidOpException.Create('FATAL: no record ' + pHead);
  end;
  var Last: Integer:= pText.IndexOf(CRLF + '[', I + Length(pHead));
  Result:= pText.Substring(I, Last - I + 2);
end;

// Adds records before the end line of a section and counts them.
function AddRecords(const pText, pTable: string; const pRecords: array of string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '#end ' + pTable + ' (\d+)');  // TMatch.Index is 1-based
  var Total: Integer:= StrToInt(M.Groups[1].Value) + Length(pRecords);
  var Recs: string:= '';
  for var R: string in pRecords do
  begin
    Recs:= Recs + R;  // dl:ok concat-in-loop@0b6f -- REVIEWED 2026-12-23 PS25-05: a handful of short ids, not a hot path
  end;
  Result:= pText.Substring(0, M.Index - 1) + Recs + '#end ' + pTable + ' ' + IntToStr(Total) + pText.Substring(M.Index - 1 + M.Length);
end;

procedure TDLT2i1V155GridcolTest.Ck(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

function TDLT2i1V155GridcolTest.Eng(const pArgs: array of string): TC4Res;
begin
  Result:= FFx.Run(pArgs);
  Result.Out:= TT2i.Lf(Result.Out);
end;

function TDLT2i1V155GridcolTest.Wd(const pMore: array of string; const pDfm: string): TC4Res;
begin
  var A: TArray<string>:= ['repo', 'write-dfm', '--repo', FY, '--dfm', pDfm, '--direction', 'repo-to-dfm'];
  for var S: string in pMore do
  begin
    A:= A + [S];
  end;
  Result:= Eng(A);
end;

class procedure TDLT2i1V155GridcolTest.PutSel(const pFile: string; const pR: TC4Res; const pIds: array of string);
begin
  var Ids: string:= '';
  for var I: Integer:= 0 to High(pIds) do
  begin
    Ids:= Ids + (if I > 0 then LF else '') + pIds[I];  // dl:ok concat-in-loop@bba3 -- REVIEWED 2026-12-23 PS25-05: a handful of short ids, not a hot path
  end;
  TT2i.WriteUtf8(pFile, '# plan ' + PlanOf(pR) + LF + Ids, False);
end;

function TDLT2i1V155GridcolTest.NewForms(const pName: string): string;
begin
  Result:= TPath.Combine(FFx.Work, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uAllKinds.dfm', 'uAllKinds.pas', 'AllKindsLoad.dpr'] do
  begin
    TFile.Copy(TPath.Combine(FSrc, F), TPath.Combine(Result, F));
  end;
end;

// Compiles the form in a folder (gated), runs its loader and returns the loader output (LF lines).
function TDLT2i1V155GridcolTest.BuildForm(const pDir: string): string;
begin
  // the loader also prints the new columns: their index, what OnGetDisplayText makes of the record, OnCustomDrawCell
  var Dpr: string:= TPath.Combine(pDir, 'AllKindsLoad.dpr');
  var T: string:= Text(Dpr).Replace('  uAllKinds in ''uAllKinds.pas'';', '  cxGridCustomTableView, cxGridDBTableView,' + LF + '  uAllKinds in ''uAllKinds.pas'';')
    .Replace('  GI: Integer;', '  GI: Integer;' + LF + '  GText: string;' + LF + '  GColumn: TcxGridDBColumn;');
  T:= T.Replace('      Writeln(''columns=''', '      GColumn := TcxGridDBColumn(GForm.FindComponent(''GridViewIMG''));' + LF + '      if GColumn <> nil then' + LF + '      begin' + LF +
    '        GText := '''';' + LF + '        GColumn.OnGetDisplayText(GColumn, nil, GText);' + LF +
    '        Writeln(''img='', GColumn.Index, ''|'', GText, ''|'', Assigned(GColumn.OnCustomDrawCell), ''|'', GColumn.DataBinding.FieldName);' + LF + '      end;' + LF +
    '      GColumn := TcxGridDBColumn(GForm.FindComponent(''colPic''));' + LF + '      if GColumn <> nil then' + LF + '        Writeln(''pic='', GColumn.Index);' + LF + '      Writeln(''columns=''');
  Put(Dpr, T);
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_dfmwrite_form_local.bat'), [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
  begin
    var Es: string:= '';
    var N: Integer:= 0;
    for var L: string in TT4e3.Lines(B.Both) do
    begin
      if (N < MaxErrLines) and TT4e3.Rx(L, 'Error|Fatal') then
      begin
        Es:= Es + (if N > 0 then ' / ' else '') + L;  // dl:ok concat-in-loop@e55b -- REVIEWED 2026-12-23 PS25-05: a handful of short ids, not a hot path
    end;
        Inc(N);
      end;
    Exit('BUILD FAILED ' + Es);
  end;
  Result:= TT4e3.RunExe(TPath.Combine(pDir, 'AllKindsLoad.exe'), [], FFx.Work).StdOut.Replace(CRLF, LF).TrimRight([#10]);
end;

// The repository with three graphical rows (STATUS, IMG, PIC) and one DL_GRID_COLUMNS place.
procedure TDLT2i1V155GridcolTest.MakeRepo;
begin
  var X: string:= TPath.Combine(FFx.Work, 'x.dlrepo');
  Eng(['repo', 'init', '--repo', X]);  // dl:ok function-result-ignored@aec4 -- REVIEWED 2026-12-23 PS25-05: set-up call, the runner discards its result too ($null = Run)
  Eng(['repo', 'seed-fb', '--ddl', TPath.Combine(FSrc, 'schema.sql'), '--repo', X, '--apply']);  // dl:ok function-result-ignored@e65c -- REVIEWED 2026-12-23 PS25-05: set-up call, the runner discards its result too ($null = Run)
  Eng(['repo', 'read-dfm', '--repo', X, '--dfm', TPath.Combine(FSrc, 'uFull.dfm'), '--direction', 'dfm-to-repo', '--apply']);  // dl:ok function-result-ignored@8608 -- REVIEWED 2026-12-23 PS25-05: set-up call, the runner discards its result too ($null = Run)
  var Bk: string:= TPath.Combine(FFx.Work, 'bk.txt');
  Eng(['repo', 'backup', '--repo', X, '--out', Bk]);  // dl:ok function-result-ignored@4e38 -- REVIEWED 2026-12-23 PS25-05: set-up call, the runner discards its result too ($null = Run)
  var T: string:= TFile.ReadAllText(Bk, TEncoding.UTF8);
  // STATUS: graphical, and the form has its column (GridViewSTATUS); IMG: graphical, two bodies, no column, no DL_GRID_COLUMNS row;
  // PIC: graphical, DL_GRID_COLUMNS puts it first in GridView as colPic
  var Status: string:= RecordOf(T, '[DL_FIELDS_INFO ORDERS|STATUS]');
  var Graphical: string:= Status.Replace('FIELD_KIND=2', 'FIELD_KIND=10').Replace('ISCALCULATED=true', 'ISCALCULATED=false');
  T:= T.Replace(Status, Graphical);
  var Img: string:= Graphical.Replace('[DL_FIELDS_INFO ORDERS|STATUS]', '[DL_FIELDS_INFO ORDERS|IMG]' + CRLF + 'DISPLAY_LABEL=Picture' + CRLF + 'GRID_DISPLAYTEXT_BODY:' + CRLF +
    ' |AText := ''P'' + {{QTY}}.AsString;' + CRLF + 'GRID_DRAWCELL_BODY:' + CRLF + ' |ADone := False;');
  var Pic: string:= Graphical.Replace('[DL_FIELDS_INFO ORDERS|STATUS]', '[DL_FIELDS_INFO ORDERS|PIC]');
  T:= AddRecords(T, 'DL_FIELDS_INFO', [Img, Pic]);  // dl:ok split-variable@9485 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  T:= AddRecords(T, 'DL_GRID_COLUMNS', ['[DL_GRID_COLUMNS frmAllKinds|GridView|colPic]' + CRLF + 'TABLE_NAME=ORDERS' + CRLF + 'FIELD_NAME=PIC' + CRLF + 'COLUMN_INDEX=0' + CRLF + CRLF]);  // dl:ok split-variable@1a33 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  TT2i.WriteUtf8(Bk, T, False);
  FY:= TPath.Combine(FFx.Work, 'y.dlrepo');
  var R: TC4Res:= Eng(['repo', 'restore', '--repo', FY, '--in', Bk]);
  Ck('G0 the repository with three graphical rows and one DL_GRID_COLUMNS place', R.Code = 0, R.Out);
end;

// G1..G6: the plan, --apply, the refused handler alone, --select, the loaded form, the second plan, read-dfm.
procedure TDLT2i1V155GridcolTest.PartPlanApply(const pForms: string);
begin
  FDfm:= TPath.Combine(pForms, 'uAllKinds.dfm');
  var Pas: string:= TPath.Combine(pForms, 'uAllKinds.pas');
  var R: TC4Res:= Wd([], FDfm);
  var ColImg: string:= IdOf(R, ColImgPat);
  var EvText: string:= IdOf(R, EvTextPat);
  var EvDraw: string:= IdOf(R, EvDrawPat);
  var ColPic: string:= IdOf(R, ColPicPat);
  Ck('G1a the column of the only view, unchecked', (R.Code = 0) and (ColImg <> ''), R.Out);
  Ck('G1b its two handlers, unchecked', (EvText <> '') and (EvDraw <> ''), R.Out);
  Ck('G1c the DL_GRID_COLUMNS place: name and index', ColPic <> '', R.Out);
  Ck('G1d a column the form has plans nothing, and no "not written" warning', not Rx(R.Out, 'GridViewSTATUS') and not Rx(R.Out, 'graphical columns are grid columns'), R.Out);
  var Ra: TC4Res:= Wd(['--apply'], FDfm);
  Ck('G2 --apply leaves the columns out', (Ra.Code = 0) and not Rx(Text(FDfm), 'GridViewIMG|colPic') and not Rx(Text(Pas), 'GridViewIMG|colPic'), Ra.Out);
  var OldDfm: string:= Text(FDfm);  // the checked property changes are in now
  var OldPas: string:= Text(Pas);
  R:= Wd([], FDfm);  // dl:ok split-variable@9000 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  ColImg:= IdOf(R, 'insert uAllKinds\.dfm GridViewIMG:  ->');  // dl:ok split-variable@da1a -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  EvText:= IdOf(R, 'insert uAllKinds\.dfm GridViewIMG OnGetDisplayText:');  // dl:ok split-variable@24e5 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  EvDraw:= IdOf(R, 'insert uAllKinds\.dfm GridViewIMG OnCustomDrawCell:');  // dl:ok split-variable@5564 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  ColPic:= IdOf(R, 'insert uAllKinds\.dfm colPic:  ->');  // dl:ok split-variable@b83c -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  PutSel(FSel, R, [EvText]);
  var Rs: TC4Res:= Wd(['--select', FSel], FDfm);
  Ck('G3 a handler without its column is refused, nothing written', (Rs.Code = 2) and Rx(Rs.Out, 'change ' + EvText + ' needs change ' + ColImg) and (Text(FDfm) = OldDfm), Rs.Out);  // dl:ok string-equality-comparison@4f91 -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
  PutSel(FSel, R, [ColPic, ColImg, EvText, EvDraw]);
  Rs:= Wd(['--select', FSel], FDfm);  // dl:ok split-variable@dc5b -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  var Nd: string:= Text(FDfm);
  var Np: string:= Text(Pas);
  Ck('G4a the DL_GRID_COLUMNS place: first column of GridView', (Rs.Code = 0) and Nd.Contains('      DataController.Summary.SummaryGroups = <>' + CRLF + '      object colPic: TcxGridDBColumn' + CRLF +
    '        DataBinding.FieldName = ''PIC''' + CRLF + '      end' + CRLF + '      object GridViewQTY: TcxGridDBColumn' + CRLF), Rs.Out + LF + Nd);
  Ck('G4b the only view: after its last column, with both handlers', Nd.Contains('        Width = 40' + CRLF + '      end' + CRLF + '      object GridViewIMG: TcxGridDBColumn' + CRLF +
    '        Caption = ''Picture''' + CRLF + '        DataBinding.FieldName = ''IMG''' + CRLF + '        OnGetDisplayText = GridViewIMGGetDisplayText' + CRLF +
    '        OnCustomDrawCell = GridViewIMGCustomDrawCell' + CRLF + '      end' + CRLF + '    end' + CRLF), Nd);
  Ck('G4c the declarations beside their neighbours', Np.Contains('    GridView: TcxGridDBTableView;' + CRLF + '    colPic: TcxGridDBColumn;' + CRLF + '    GridViewQTY: TcxGridDBColumn;' + CRLF +
    '    GridViewSTATUS: TcxGridDBColumn;' + CRLF + '    GridViewIMG: TcxGridDBColumn;' + CRLF), Np);
  Ck('G4d the handler declarations', Np.Contains('    procedure GridViewIMGGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);' + CRLF +
    '    procedure GridViewIMGCustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);' + CRLF +
    '  private' + CRLF), Np);
  Ck('G4e the methods: a DLFR region each, the macro is the field component',
    Rx(Np, '(?s)procedure TfrmAllKinds\.GridViewIMGGetDisplayText\([^\r\n]*\r\nbegin\r\n  \{\$REGION ''DLFR GridViewIMG\.OnGetDisplayText[^\r\n]*\r\n.*AText := ''P'' \+ memOrdersQTY\.AsString;\r\n.*\{\$ENDREGION[^\r\n]*\r\nend;') and
    Rx(Np, '(?s)procedure TfrmAllKinds\.GridViewIMGCustomDrawCell\([^\r\n]*\r\nbegin\r\n  \{\$REGION ''DLFR GridViewIMG\.OnCustomDrawCell[^\r\n]*\r\n.*ADone := False;\r\n') and
    not Rx(Np, '\{\{'), Np);
  var KeepPas: string:= Np.Replace('    colPic: TcxGridDBColumn;' + CRLF, '').Replace('    GridViewIMG: TcxGridDBColumn;' + CRLF, '');
  KeepPas:= TRegEx.Replace(KeepPas, '(?m)^    procedure GridViewIMG\w+\([^\r\n]*\r\n', '', [roIgnoreCase]);  // dl:ok split-variable@7a1f -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  KeepPas:= TRegEx.Replace(KeepPas, '(?s)procedure TfrmAllKinds\.GridViewIMG\w+\(.*?\r\nend;\r\n\r\n', '', [roIgnoreCase]);  // dl:ok split-variable@0924 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  var KeepDfm: string:= TRegEx.Replace(Nd, '(?ms)^      object (colPic|GridViewIMG): .*?^      end\r\n', '', [roIgnoreCase]);
  Ck('G4f nothing else in the unit and the DFM', (KeepPas = OldPas) and (KeepDfm = OldDfm), KeepPas + LF + '----' + LF + KeepDfm);  // dl:ok string-equality-comparison@eec7 -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
  var After: string:= BuildForm(pForms);
  Ck('G5 the form compiles and loads, the columns at their index, the handler runs', Rx(After, 'LOADED') and Rx(After, '(?m)^columns=4,2\r?$') and
    Rx(After, '(?m)^img=3\|P5\|TRUE\|IMG\r?$') and Rx(After, '(?m)^pic=0\r?$'), After);
  var R2: TC4Res:= Wd([], FDfm);
  Ck('G6a a second plan has nothing more to do for the columns', (R2.Code = 0) and not Rx(R2.Out, 'GridViewIMG|colPic'), R2.Out);
  var Rr: TC4Res:= Eng(['repo', 'read-dfm', '--repo', FY, '--dfm', FDfm, '--direction', 'dfm-to-repo']);
  Ck('G6b read-dfm: the handlers hold the stored code, no field row changes', (Rr.Code = 0) and not Rx(Rr.Out, 'DL_FIELDS_INFO ORDERS\|(IMG|PIC)') and
    Rx(Rr.Out, 'insert DL_GRID_COLUMNS frmAllKinds\|GridView\|GridViewIMG:'), Rr.Out);
end;

procedure TDLT2i1V155GridcolTest.PartRefusals;
begin
  var Cf: string:= NewForms('clash');
  var CPas: string:= TPath.Combine(Cf, 'uAllKinds.pas');
  Put(CPas, Text(CPas).Replace('    function Used: Integer;', '    function Used: Integer;' + LF + '    function GridViewIMG: Integer;'));
  var R: TC4Res:= Wd([], TPath.Combine(Cf, 'uAllKinds.dfm'));
  Ck('G7a a name the unit already has: the column is BLOCKED', Rx(R.Out, 'insert uAllKinds\.dfm GridViewIMG:  -> [^\n]*\n  BLOCKED: uAllKinds\.pas: the unit already has GridViewIMG'), R.Out);
  Ck('G7b a blocked column gets no handlers; the other column is planned', not Rx(R.Out, 'GridViewIMG On') and Rx(R.Out, 'insert uAllKinds\.dfm colPic:  -> [^\n]*\n  \(unchecked\)'), R.Out);
  var Uf: string:= NewForms('units');
  var UPas: string:= TPath.Combine(Uf, 'uAllKinds.pas');
  Put(UPas, Text(UPas).Replace('cxGraphics, ', ''));
  R:= Wd([], TPath.Combine(Uf, 'uAllKinds.dfm'));  // dl:ok split-variable@057e -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  Ck('G7c no cxGraphics: OnCustomDrawCell BLOCKED, OnGetDisplayText unchecked', Rx(R.Out, 'GridViewIMG OnCustomDrawCell:  -> GridViewIMGCustomDrawCell\n  BLOCKED: the interface section of the unit does not use cxGraphics') and
    Rx(R.Out, 'GridViewIMG OnGetDisplayText:  -> GridViewIMGGetDisplayText\n  \(unchecked\)'), R.Out);
  var Vf: string:= NewForms('views');
  var VDfm: string:= TPath.Combine(Vf, 'uAllKinds.dfm');
  Put(VDfm, Text(VDfm).Replace('    object GridLevel: TcxGridLevel', '    object GridView2: TcxGridDBTableView' + LF + '      DataController.DataSource = dsOrders' + LF + '    end' + LF + '    object GridLevel: TcxGridLevel'));
  Put(TPath.Combine(Vf, 'uAllKinds.pas'), Text(TPath.Combine(Vf, 'uAllKinds.pas')).Replace('    GridLevel: TcxGridLevel;', '    GridView2: TcxGridDBTableView;' + LF + '    GridLevel: TcxGridLevel;'));
  R:= Wd([], VDfm);  // dl:ok split-variable@8f63 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  Ck('G7d two views and no DL_GRID_COLUMNS row: not written, said why; the named place still is', not Rx(R.Out, 'insert uAllKinds\.dfm GridView2?IMG') and
    Rx(R.Out, 'warning: uAllKinds\.dfm memOrders: graphical column IMG not written: 2 grid views show the dataset \(GridView, GridView2\) and DL_GRID_COLUMNS names none') and
    Rx(R.Out, 'insert uAllKinds\.dfm colPic:'), R.Out);
end;

// REVFIX (1.55 final review #4): a new grid column of a view on a BDE dataset obeys fieldrepo.bde.
procedure TDLT2i1V155GridcolTest.PartBde;
begin
  for var Ix: Integer:= 0 to High(Policies) do
  begin
    var Name: string:= 'g8' + Policies[Ix, 0];
    var Pol: string:= Policies[Ix, 1];
    var Want: string:= Policies[Ix, 2];
    var Gp: string:= TPath.Combine(FFx.Work, Name);
    var Gd: string:= TPath.Combine(Gp, 'f');
    TDirectory.CreateDirectory(Gd);
    for var F: string in ['uAllKinds.dfm', 'uAllKinds.pas'] do
    begin
      Put(TPath.Combine(Gd, F), Text(TPath.Combine(FSrc, F)).Replace('memOrders: TFDMemTable', 'memOrders: TTable'));
    end;
    TDirectory.CreateDirectory(TPath.Combine(Gp, '_D-RAG'));
    TT2i.WriteUtf8(TPath.Combine(Gp, '_D-RAG\drag-lint-project.json'), '{"fieldrepo": {"bde": "' + Pol + '"}}', False);
    var GDfm: string:= TPath.Combine(Gd, 'uAllKinds.dfm');
    var R: TC4Res:= Wd([], GDfm);
    Ck('G8 BDE ' + Pol + ': the new grid column is ' + Want, (R.Code = 0) and Rx(R.Out, 'insert uAllKinds\.dfm GridViewIMG:  -> TcxGridDBColumn; [^\n]*\n  ' + Want), R.Out);
    if Pol <> 'full' then
    begin
      Ck('G8b BDE ' + Pol + ': its handlers are not offered', not Rx(R.Out, 'GridViewIMG On\w+:'), R.Out);
      var GOld: string:= Text(GDfm);
      var Sel: string:= TPath.Combine(FFx.Work, 'g8.sel');
      PutSel(Sel, R, [IdOf(R, 'insert uAllKinds\.dfm GridViewIMG:')]);
      var Rs: TC4Res:= Wd(['--select', Sel], GDfm);
      Ck('G8c BDE ' + Pol + ': selecting it is refused, the DFM stays', (Rs.Code = 2) and Rx(Rs.Out, 'is blocked: BDE') and (Text(GDfm) = GOld), Rs.Out);  // dl:ok string-equality-comparison@e4aa -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
    end
    else
    begin
      Ck('G8b control (full): its handlers are offered', Rx(R.Out, 'GridViewIMG OnGetDisplayText:'), R.Out);
    end;
  end;
end;

procedure TDLT2i1V155GridcolTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2igridcol');
  try
    FSrc:= TDLPaths.Repo('tests\fixtures\fieldrepo\dfmwrite');
    FSel:= TPath.Combine(FFx.Work, 'g.sel');
    MakeRepo;
    PartPlanApply(NewForms('cols'));
    PartRefusals;
    PartBde;
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLT2i1V155GridcolTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1V155GridcolTest.I1V155GridcolCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function GridcolIds: TArray<string>;
begin
  Result:= ['G0 the repository with three graphical rows and one DL_GRID_COLUMNS place', 'G1a the column of the only view, unchecked', 'G1b its two handlers, unchecked',
    'G1c the DL_GRID_COLUMNS place: name and index', 'G1d a column the form has plans nothing, and no "not written" warning', 'G2 --apply leaves the columns out',
    'G3 a handler without its column is refused, nothing written', 'G4a the DL_GRID_COLUMNS place: first column of GridView',
    'G4b the only view: after its last column, with both handlers', 'G4c the declarations beside their neighbours', 'G4d the handler declarations',
    'G4e the methods: a DLFR region each, the macro is the field component', 'G4f nothing else in the unit and the DFM',
    'G5 the form compiles and loads, the columns at their index, the handler runs', 'G6a a second plan has nothing more to do for the columns',
    'G6b read-dfm: the handlers hold the stored code, no field row changes', 'G7a a name the unit already has: the column is BLOCKED',
    'G7b a blocked column gets no handlers; the other column is planned', 'G7c no cxGraphics: OnCustomDrawCell BLOCKED, OnGetDisplayText unchecked',
    'G7d two views and no DL_GRID_COLUMNS row: not written, said why; the named place still is'];
  for var Ix: Integer:= 0 to High(Policies) do
  begin
    Result:= Result + ['G8 BDE ' + Policies[Ix, 1] + ': the new grid column is ' + Policies[Ix, 2]];
    if Policies[Ix, 1] = 'full' then  // dl:ok string-equality-comparison@9d24 -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
    begin
      Result:= Result + ['G8b control (full): its handlers are offered']
    end
    else
    begin
      Result:= Result + ['G8b BDE ' + Policies[Ix, 1] + ': its handlers are not offered', 'G8c BDE ' + Policies[Ix, 1] + ': selecting it is refused, the DFM stays'];
    end;
  end;
end;

initialization
  GL1:= TEncoding.GetEncoding(28591);  // dl:ok magic-literal@63ba, large-magic-number@63ba -- REVIEWED 2026-12-23 PS25-05: ISO 8859-1 code page, the runner reads and writes the forms as Latin1
  TC4Registry.Add('I1V155GridcolCheck', GridcolIds);
  TDUnitX.RegisterTestFixture(TDLT2i1V155GridcolTest);

finalization
  GL1.Free;

end.
