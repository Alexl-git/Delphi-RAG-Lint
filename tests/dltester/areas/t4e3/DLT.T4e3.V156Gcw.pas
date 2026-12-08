unit DLT.T4e3.V156Gcw;

/// <summary>Twin of run_v156_GCW.ps1 : GridEditorWriteTests.exe (built gated) plus repo write-dfm on the dfmwrite fixture form for the in-place editor of grid columns (E1 dry run, E2 --apply / --select, E3 checked editors with golden bytes, E4 written bytes + convert.exe round trip, E5 the form compiled and loaded, E6 same class other properties, E7 a new column, E8 refusals, E9 missing handlers); 32 checks -> 32 tests.</summary>
/// <remarks>Port of run_v156_GCW.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. The runner never stops on a red check; the twin mirrors that (only a missing engine aborts it, F0). Each NewRepo call of the runner records its own "E0 repository <name> restored" check, at the same position here. Engine output is normalised to LF lines (the runner joins PowerShell lines with LF). An exception inside a step is recorded red (ABORT) and ends the sequence. convert.exe (E4b) is the RAD Studio DFM converter, not a compiler, so it is not gated. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_GCW.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V156GcwTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3V156GcwCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
 System.Generics.Collections,
  System.StrUtils,
  DLT.T4e3.Common;

const
  CHECKS: array[0..31] of string = (
    'F0 engine exe present',
    'U0 the unit tests build',
    'U1 unit tests (SUMMARY pass=27 fail=0), none skipped',
    'E0 repository y restored',
    'E1a one change per column, the whole editor on one line, unchecked: the form does not load the class yet',
    'E1b the warning names the class and the unit that registers it',
    'E1c a row whose column the form lacks: a warning, no change; a row without an editor: nothing',
    'E1d a dry run writes no byte',
    'E2a --apply leaves the unchecked editors out',
    'E2b --select writes the one it names: after DataBinding, class first',
    'E2c nothing else in the DFM, the unit untouched',
    'E3a the unit uses cxCurrencyEdit and cxDropDownEdit: both changes are checked, no warning',
    'E3b --apply writes both: golden bytes of the two columns',
    'E3c nothing else in the DFM, the unit untouched, a backup of the DFM',
    'E4a a second plan reads the written file: nothing more to do for the editors',
    'E4b convert.exe: to binary and back gives the same text',
    'E5 the form compiles and loads: both columns have their editor class and its properties',
    'E0 repository y2 restored',
    'E6a the same class, other properties: old -> new, checked without the unit; the combo box is still unchecked',
    'E6b --apply replaces the stated lines, nothing else',
    'E0 repository y3 restored',
    'E7a the new column shows its editor; a warning names cxLabel',
    'E7b the block: binding, class, properties',
    'E7c a second plan has nothing to do for it',
    'E0 repository y4 restored',
    'E8a PROPERTIES with a line that is not a Properties line: BLOCKED',
    'E8b a column of a field the selection removes gets no editor',
    'E0 repository y5 restored',
    'E9a the column exists: one unchecked handler per missing event, no column insert',
    'E9b --apply never writes them',
    'E9c --select of one handler needs no column: the DFM assigns it, the unit declares and holds it',
    'E9d the assigned handler is not planned again; the other one still is');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  QTY_NEW = 'TcxCurrencyEditProperties; Properties\.DisplayFormat = ''0\.00''; Properties\.Nullable = False';
  STATUS_NEW = 'TcxComboBoxProperties; Properties\.Items\.Strings = \( ''one'' ''it''#39''s two''\)';
  QTY_LINES = '        PropertiesClassName = ''TcxCurrencyEditProperties'''#13#10'        Properties.DisplayFormat = ''0.00'''#13#10 +
    '        Properties.Nullable = False'#13#10;
  STATUS_LINES = '        PropertiesClassName = ''TcxComboBoxProperties'''#13#10'        Properties.Items.Strings = ('#13#10'          ''one'''#13#10 +
    '          ''it''#39''s two'')'#13#10;
  CONVERT_EXE = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\convert.exe'; // dl:ok hardcoded-absolute-path@05e0 -- REVIEWED 2026-12-08 DTEST4E-LINT: the RAD Studio 37.0 DFM converter the runner calls by this path

var
  GWork: string;
  GSrc: string;
  GBase: string;
  GDfm: string;
  GY: string;
  GLatin: TEncoding;

function Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
  Result.StdOut:= Result.StdOut.Replace(#13#10, #10);
end;

function Wd(const pMore: array of string; const pDfm, pRepo: string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'write-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'repo-to-dfm'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Eng(A);
end;

function Text(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(pFile, GLatin);
end;

procedure Put(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText.Replace(#13#10, #10).Replace(#10, #13#10), GLatin);
end;

function IdOf(const pR: TDLProcResult; const pPattern: string): string;
begin
  var M: TMatch:= TRegEx.Match(pR.StdOut, '(?m)^\[(\d+)\] ' + pPattern);
  if M.Success then  // dl:ok ifthen-to-if-expression@b6d6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner IfThen shape one-to-one
    Result:= M.Groups[1].Value
  else
    Result:= '';
end;

function PlanOf(const pR: TDLProcResult): string;
begin
  var M: TMatch:= TRegEx.Match(pR.StdOut, '(?m)^# plan ([0-9a-f]{16})$');
  if M.Success then  // dl:ok ifthen-to-if-expression@b6d6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner IfThen shape one-to-one
    Result:= M.Groups[1].Value
  else
    Result:= 'none';
end;

procedure PutSel(const pFile: string; const pR: TDLProcResult; const pIds: array of string);
begin
  var Ids: string:= '';
  for var I: Integer:= 0 to High(pIds) do
    Ids:= Ids + (if I > 0 then #10 else '') + pIds[I];
  TT4e3.WriteUtf8(pFile, '# plan ' + PlanOf(pR) + #10 + Ids);
end;

function RecordOf(const pText, pHead: string): string;
begin
  var I: Integer:= Pos(pHead, pText) - 1;
  if I < 0 then
    raise Exception.Create('no record ' + pHead);  // dl:ok raise-bare-exception@6ec5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
  var E: Integer:= PosEx(#13#10'[', pText, I + Length(pHead) + 1) - 1;
  Result:= Copy(pText, I + 1, E - I + 2);
end;

function AddRecords(const pText, pTable: string; const pRecords: array of string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '#end ' + pTable + ' (\d+)');
  var N: Integer:= StrToInt(M.Groups[1].Value) + Length(pRecords);
  var Recs: string:= '';
  for var R: string in pRecords do
    Recs:= Recs + R;  // dl:ok concat-in-loop@0b6f -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  Result:= Copy(pText, 1, M.Index - 1) + Recs + '#end ' + pTable + ' ' + IntToStr(N) + Copy(pText, M.Index + M.Length, MaxInt);
end;

function GridRecord(const pColumn, pField: string; pIndex: Integer; const pClass: string; const pProps: array of string): string;
begin
  Result:= '[DL_GRID_COLUMNS frmAllKinds|GridView|' + pColumn + ']'#13#10'TABLE_NAME=ORDERS'#13#10'FIELD_NAME=' + pField + #13#10'COLUMN_INDEX=' + IntToStr(pIndex) + #13#10;
  if pClass <> '' then
    Result:= Result + 'PROPERTIES_CLASS_NAME=' + pClass + #13#10;
  if Length(pProps) > 0 then
  begin
    Result:= Result + 'PROPERTIES:'#13#10;
    for var P: string in pProps do
      Result:= Result + ' |' + P + #13#10;
  end;
  Result:= Result + #13#10;
end;

function NewRepo(pSeq: TT4e3Seq; const pName: string; const pRecords: array of string; const pFrom: string): string;
begin
  var Bk: string:= TPath.Combine(GWork, pName + '.txt');
  TT4e3.WriteUtf8(Bk, AddRecords(pFrom, 'DL_GRID_COLUMNS', pRecords));
  Result:= TPath.Combine(GWork, pName + '.dlrepo');
  var R: TDLProcResult:= Eng(['repo', 'restore', '--repo', Result, '--in', Bk]);
  pSeq.Add(R.ExitCode = 0, R.StdOut);
end;

function NewForms(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uAllKinds.dfm', 'uAllKinds.pas', 'AllKindsLoad.dpr'] do
    TFile.Copy(TPath.Combine(GSrc, F), TPath.Combine(Result, F));
end;

procedure UseEditorUnits(const pDir: string);
begin
  var P: string:= TPath.Combine(pDir, 'uAllKinds.pas');
  Put(P, Text(P).Replace('cxGridDBTableView, cxGridLevel,', 'cxGridDBTableView, cxCurrencyEdit, cxDropDownEdit, cxGridLevel,'));
end;

function BuildForm(const pDir: string): string;
begin
  var Dpr: string:= TPath.Combine(pDir, 'AllKindsLoad.dpr');
  var T: string:= Text(Dpr).Replace('  uAllKinds in ''uAllKinds.pas'';',
    '  cxEdit, cxCurrencyEdit, cxDropDownEdit, cxGridCustomTableView, cxGridDBTableView,'#10'  uAllKinds in ''uAllKinds.pas'';');
  T:= T.Replace('      Writeln(''columns=''',
    '      Writeln(''qty='', GForm.GridViewQTY.PropertiesClassName, ''|'', (GForm.GridViewQTY.Properties as TcxCurrencyEditProperties).DisplayFormat, ''|'', ' +
    '(GForm.GridViewQTY.Properties as TcxCurrencyEditProperties).Nullable);'#10 +
    '      Writeln(''status='', GForm.GridViewSTATUS.PropertiesClassName, ''|'', (GForm.GridViewSTATUS.Properties as TcxComboBoxProperties).Items.CommaText, ''|'', ' +
    'GForm.GridViewSTATUS.Width);'#10'      Writeln(''columns=''');
  Put(Dpr, T);
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_dfmwrite_form_local.bat'), [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
    Exit('BUILD FAILED ' + Copy(B.Both, Length(B.Both) - 600, 600));  // dl:ok magic-literal@6cf9, large-magic-number@6cf9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  Result:= TT4e3.RunExe(TPath.Combine(pDir, 'AllKindsLoad.exe'), [], GWork).StdOut.Replace(#13#10, #10);
end;

procedure SectionE1E2(pSeq: TT4e3Seq; var pStatus: string);
begin
  var Forms: string:= NewForms('dry');
  GDfm:= TPath.Combine(Forms, 'uAllKinds.dfm');
  var Pas: string:= TPath.Combine(Forms, 'uAllKinds.pas');
  var OldDfm: string:= Text(GDfm);
  var R: TDLProcResult:= Wd([], GDfm, GY);
  var IdQty: string:= IdOf(R, 'update uAllKinds\.dfm GridViewQTY Properties:  -> ' + QTY_NEW + '\n  \(unchecked\)');
  var IdSta: string:= IdOf(R, 'update uAllKinds\.dfm GridViewSTATUS Properties:  -> ' + STATUS_NEW + '\n  \(unchecked\)');
  pSeq.Add((R.ExitCode = 0) and (IdQty <> '') and (IdSta <> ''), R.StdOut);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'warning: uAllKinds\.dfm GridViewQTY: the editor TcxCurrencyEditProperties is new to the form, which loads only when the unit that registers the class \(cxCurrencyEdit\) is in the project: the change is unchecked')
    and TT4e3.Rx(R.StdOut, 'GridViewSTATUS: the editor TcxComboBoxProperties is new to the form[^\n]*\(cxDropDownEdit\)'), R.StdOut);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'warning: uAllKinds\.dfm memOrders: the editor of colGone is not written: GridView has no such column')
    and not TT4e3.Rx(R.StdOut, '\] \w+ uAllKinds\.dfm colGone') and not TT4e3.Rx(R.StdOut, 'colNoEditor'), R.StdOut);
  pSeq.Add(Text(GDfm) = OldDfm);
  var Ra: TDLProcResult:= Wd(['--apply'], GDfm, GY);
  pSeq.Add((Ra.ExitCode = 0) and not TT4e3.Rx(Text(GDfm), 'PropertiesClassName'), Ra.StdOut);
  var Applied: string:= Text(GDfm);
  var OldPas: string:= Text(Pas);
  R:= Wd([], GDfm, GY);
  IdQty:= IdOf(R, 'update uAllKinds\.dfm GridViewQTY Properties:');
  var Sel: string:= TPath.Combine(GWork, 'e.sel');
  PutSel(Sel, R, [IdQty]);
  var Rs: TDLProcResult:= Wd(['--select', Sel], GDfm, GY);
  var Nd: string:= Text(GDfm);
  pSeq.Add((Rs.ExitCode = 0) and Nd.Contains('      object GridViewQTY: TcxGridDBColumn'#13#10'        DataBinding.FieldName = ''QTY'''#13#10 + QTY_LINES + '      end'#13#10)
    and not TT4e3.Rx(Nd, 'TcxComboBoxProperties'), Rs.StdOut + #10 + Nd);
  pSeq.Add((Nd.Replace(QTY_LINES, '') = Applied) and (Text(Pas) = OldPas), Nd);
  pStatus:= '';
end;

procedure SectionE3E4E5(pSeq: TT4e3Seq; out pForms: string);
begin
  pForms:= NewForms('checked');
  GDfm:= TPath.Combine(pForms, 'uAllKinds.dfm');
  var Pas: string:= TPath.Combine(pForms, 'uAllKinds.pas');
  Wd(['--apply'], GDfm, GY);
  UseEditorUnits(pForms);
  var Applied: string:= Text(GDfm);
  var OldPas: string:= Text(Pas);
  var R: TDLProcResult:= Wd([], GDfm, GY);
  pSeq.Add(TT4e3.Rx(R.StdOut, '(?m)^\[\d+\] update uAllKinds\.dfm GridViewQTY Properties:  -> ' + QTY_NEW + '$(?!\n  \()')
    and TT4e3.Rx(R.StdOut, '(?m)^\[\d+\] update uAllKinds\.dfm GridViewSTATUS Properties:  -> ' + STATUS_NEW + '$(?!\n  \()')
    and not TT4e3.Rx(R.StdOut, 'is new to the form'), R.StdOut);
  var Ra: TDLProcResult:= Wd(['--apply'], GDfm, GY);
  var Nd: string:= Text(GDfm);
  var Golden: string:= '      object GridViewQTY: TcxGridDBColumn'#13#10'        DataBinding.FieldName = ''QTY'''#13#10 + QTY_LINES +
    '      end'#13#10'      object GridViewSTATUS: TcxGridDBColumn'#13#10'        Caption = ''Status'''#13#10 + STATUS_LINES + '        Width = 40'#13#10'      end'#13#10;
  pSeq.Add((Ra.ExitCode = 0) and TT4e3.Rx(Ra.StdOut, 'applied: 2 changes') and Nd.Contains(Golden), Ra.StdOut + #10 + Nd);
  var Backups: Integer:= 0;
  for var F: string in TDirectory.GetFiles(pForms) do
    if TT4e3.Rx(TPath.GetFileName(F), '^uAllKinds\.dfm\.before-write-dfm-') then
      Inc(Backups);
  pSeq.Add((Nd.Replace(QTY_LINES, '').Replace(STATUS_LINES, '') = Applied) and (Text(Pas) = OldPas) and (Backups >= 1), Nd);
  var R2: TDLProcResult:= Wd([], GDfm, GY);
  pSeq.Add((R2.ExitCode = 0) and not TT4e3.Rx(R2.StdOut, 'Properties:') and not TT4e3.Rx(R2.StdOut, 'is new to the form'), R2.StdOut);
  var Cd: string:= TPath.Combine(GWork, 'conv');
  TDirectory.CreateDirectory(Cd);
  var A: string:= TPath.Combine(Cd, 'a.dfm');
  TFile.Copy(GDfm, A);
  var First: Integer:= -1;
  if TFile.Exists(CONVERT_EXE) then
  begin
    TDLProcess.Run(CONVERT_EXE, ['-i', '-b', A], Cd);
    var Bytes: TBytes:= TFile.ReadAllBytes(A);
    if Length(Bytes) > 0 then
      First:= Bytes[0];
    TDLProcess.Run(CONVERT_EXE, ['-i', '-t', A], Cd);
  end;
  pSeq.Add(((First = $FF) or (First = $54)) and (Text(A) = Nd), 'first byte ' + IntToStr(First));  // dl:ok magic-literal@21ba -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var After: string:= BuildForm(pForms);
  pSeq.Add(After.Contains('LOADED') and TT4e3.Rx(After, '(?m)^qty=TcxCurrencyEditProperties\|0\.00\|FALSE\r?$')
    and TT4e3.Rx(After, '(?m)^status=TcxComboBoxProperties\|one,"it''s two"\|40\r?$'), After);
end;

procedure SectionE6E7(pSeq: TT4e3Seq; const pSta: string);
begin
  var Qty2: string:= GridRecord('GridViewQTY', 'QTY', 0, 'TcxCurrencyEditProperties', ['Properties.DisplayFormat = ''0.000''']);
  var Y2: string:= NewRepo(pSeq, 'y2', [Qty2, pSta], GBase);
  var Forms: string:= NewForms('same');
  GDfm:= TPath.Combine(Forms, 'uAllKinds.dfm');
  Wd(['--apply'], GDfm, GY);
  Put(GDfm, Text(GDfm).Replace('        DataBinding.FieldName = ''QTY'''#13#10, '        DataBinding.FieldName = ''QTY'''#13#10 + QTY_LINES));  // dl:ok duplicate-code@8382 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Applied: string:= Text(GDfm);
  var R: TDLProcResult:= Wd([], GDfm, Y2);
  pSeq.Add(TT4e3.Rx(R.StdOut, '(?m)^\[\d+\] update uAllKinds\.dfm GridViewQTY Properties: ' + QTY_NEW
    + ' -> TcxCurrencyEditProperties; Properties\.DisplayFormat = ''0\.000''$(?!\n  \()')
    and TT4e3.Rx(R.StdOut, 'GridViewSTATUS Properties:  -> ' + STATUS_NEW + '\n  \(unchecked\)') and not TT4e3.Rx(R.StdOut, 'GridViewQTY: the editor'), R.StdOut);
  var Ra: TDLProcResult:= Wd(['--apply'], GDfm, Y2);
  var Nd: string:= Text(GDfm);
  pSeq.Add((Ra.ExitCode = 0) and (Nd = Applied.Replace(QTY_LINES, '        PropertiesClassName = ''TcxCurrencyEditProperties'''#13#10 +
    '        Properties.DisplayFormat = ''0.000'''#13#10)), Ra.StdOut + #10 + Nd);
  var PicRow: string:= GridRecord('colPic', 'PIC', 0, 'TcxLabelProperties', ['Properties.Alignment.Horz = taCenter']);
  var Y3: string:= NewRepo(pSeq, 'y3', [PicRow], GBase);
  Forms:= NewForms('pic');
  GDfm:= TPath.Combine(Forms, 'uAllKinds.dfm');
  Wd(['--apply'], GDfm, Y3);
  R:= Wd([], GDfm, Y3);
  var ColPic: string:= IdOf(R, 'insert uAllKinds\.dfm colPic:  -> TcxGridDBColumn; GridView index 0; DataBinding\.FieldName = ''PIC''; ' +
    'PropertiesClassName = ''TcxLabelProperties''; Properties\.Alignment\.Horz = taCenter\n  \(unchecked\)');
  pSeq.Add((ColPic <> '') and TT4e3.Rx(R.StdOut, 'warning: uAllKinds\.dfm colPic: the editor TcxLabelProperties is new to the form[^\n]*\(cxLabel\)'), R.StdOut);
  var Sel: string:= TPath.Combine(GWork, 'e.sel');
  PutSel(Sel, R, [ColPic]);
  var Rs: TDLProcResult:= Wd(['--select', Sel], GDfm, Y3);
  Nd:= Text(GDfm);
  pSeq.Add((Rs.ExitCode = 0) and Nd.Contains('      object colPic: TcxGridDBColumn'#13#10'        DataBinding.FieldName = ''PIC'''#13#10 +
    '        PropertiesClassName = ''TcxLabelProperties'''#13#10'        Properties.Alignment.Horz = taCenter'#13#10'      end'#13#10 +
    '      object GridViewQTY: TcxGridDBColumn'#13#10), Rs.StdOut + #10 + Nd);
  var R2: TDLProcResult:= Wd([], GDfm, Y3);
  pSeq.Add((R2.ExitCode = 0) and not TT4e3.Rx(R2.StdOut, 'colPic'), R2.StdOut);
end;

procedure SectionE8E9(pSeq: TT4e3Seq; const pStatus: string);
begin
  var Bad: string:= GridRecord('GridViewQTY', 'QTY', 0, 'TcxCurrencyEditProperties', ['Width = 9']);
  var Y4: string:= NewRepo(pSeq, 'y4', [Bad], GBase);
  var Forms: string:= NewForms('bad');
  GDfm:= TPath.Combine(Forms, 'uAllKinds.dfm');
  var R: TDLProcResult:= Wd([], GDfm, Y4);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'update uAllKinds\.dfm GridViewQTY Properties:[^\n]*\n  BLOCKED: uAllKinds\.dfm: not a line of Properties\.\*: Width = 9'), R.StdOut);
  R:= Wd(['--dataset', 'memOrders', '--names', 'ID'], GDfm, GY);
  pSeq.Add(TT4e3.Rx(R.StdOut, 'update uAllKinds\.dfm GridViewQTY Properties:[^\n]*\n  BLOCKED: the column shows a field that is not in the selection'), R.StdOut);
  var Graphical: string:= pStatus.Replace('FIELD_KIND=2', 'FIELD_KIND=10').Replace('ISCALCULATED=true', 'ISCALCULATED=false')
    .Replace('[DL_FIELDS_INFO ORDERS|STATUS]', '[DL_FIELDS_INFO ORDERS|STATUS]'#13#10'GRID_DISPLAYTEXT_BODY:'#13#10' |AText := ''S'';'#13#10 +
    'GRID_DRAWCELL_BODY:'#13#10' |ADone := False;');
  var Y5: string:= NewRepo(pSeq, 'y5', [], GBase.Replace(pStatus, Graphical));
  Forms:= NewForms('events');
  GDfm:= TPath.Combine(Forms, 'uAllKinds.dfm');
  var Pas: string:= TPath.Combine(Forms, 'uAllKinds.pas');
  Wd(['--apply'], GDfm, Y5);
  R:= Wd([], GDfm, Y5);
  var EvText: string:= IdOf(R, 'insert uAllKinds\.dfm GridViewSTATUS OnGetDisplayText:  -> GridViewSTATUSGetDisplayText\n  \(unchecked\)');
  var EvDraw: string:= IdOf(R, 'insert uAllKinds\.dfm GridViewSTATUS OnCustomDrawCell:  -> GridViewSTATUSCustomDrawCell\n  \(unchecked\)');
  pSeq.Add((EvText <> '') and (EvDraw <> '') and not TT4e3.Rx(R.StdOut, 'insert uAllKinds\.dfm GridViewSTATUS:'), R.StdOut);
  var Before: string:= Text(GDfm);
  var Ra: TDLProcResult:= Wd(['--apply'], GDfm, Y5);
  pSeq.Add((Ra.ExitCode = 0) and (Text(GDfm) = Before), Ra.StdOut);
  var Sel: string:= TPath.Combine(GWork, 'e.sel');
  PutSel(Sel, R, [EvText]);
  var Rs: TDLProcResult:= Wd(['--select', Sel], GDfm, Y5);
  var Nd: string:= Text(GDfm);
  var Np: string:= Text(Pas);
  pSeq.Add((Rs.ExitCode = 0) and Nd.Contains('      object GridViewSTATUS: TcxGridDBColumn'#13#10'        Caption = ''Status'''#13#10'        Width = 40'#13#10 +
    '        OnGetDisplayText = GridViewSTATUSGetDisplayText'#13#10'      end'#13#10)
    and TT4e3.Rx(Np, '(?s)procedure TfrmAllKinds\.GridViewSTATUSGetDisplayText\([^\r\n]*\r\nbegin\r\n.*AText := ''S'';') and not TT4e3.Rx(Np, 'GridViewSTATUSCustomDrawCell'),
    Rs.StdOut + #10 + Nd);
  var R2: TDLProcResult:= Wd([], GDfm, Y5);
  pSeq.Add(not TT4e3.Rx(R2.StdOut, 'GridViewSTATUS OnGetDisplayText')
    and TT4e3.Rx(R2.StdOut, 'insert uAllKinds\.dfm GridViewSTATUS OnCustomDrawCell:  -> GridViewSTATUSCustomDrawCell\n  \(unchecked\)'), R2.StdOut);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  GSrc:= TDLPaths.Repo('tests\fixtures\fieldrepo\dfmwrite');
  GLatin:= TEncoding.GetEncoding(28591); // dl:ok magic-literal@b852, large-magic-number@b852 -- REVIEWED 2026-12-08 DTEST4E-LINT: ISO-8859-1 code page = the runner's [Text.Encoding]::Latin1; REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  try
    try  // dl:ok duplicate-code@2dd0 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
      if not pSeq.Add((TDLPaths.EngineExe <> '') and TFile.Exists(TDLPaths.EngineExe), 'engine exe not found', True) then
        Exit;
      TT4e3.BuildSoft(pSeq, 'build\_build_fieldrepo_grideditor_tests_local.bat', [pWork], 'Error: E\d+');
      var UExe: string:= TPath.Combine(pWork, 'GridEditorWriteTests.exe');
      var Sum: string:= '';
      var Code: Integer:= -1;
      if TFile.Exists(UExe) then
      begin
        var U: TDLProcResult:= TT4e3.RunExe(UExe, [], pWork);
        Code:= U.ExitCode;
        Sum:= TT4e3.LastLine(U.StdOut, '^SUMMARY ');
      end;
      pSeq.Add((Code = 0) and (Sum = 'SUMMARY pass=27 fail=0'), 'exit=' + IntToStr(Code) + ' ' + Sum);
      var X: string:= TPath.Combine(pWork, 'x.dlrepo');
      Eng(['repo', 'init', '--repo', X]);
      Eng(['repo', 'seed-fb', '--ddl', TPath.Combine(GSrc, 'schema.sql'), '--repo', X, '--apply']);
      Eng(['repo', 'read-dfm', '--repo', X, '--dfm', TPath.Combine(GSrc, 'uFull.dfm'), '--direction', 'dfm-to-repo', '--apply']);
      var Bk: string:= TPath.Combine(pWork, 'bk.txt');
      Eng(['repo', 'backup', '--repo', X, '--out', Bk]);
      var T: string:= TFile.ReadAllText(Bk, TEncoding.UTF8);
      var Status: string:= RecordOf(T, '[DL_FIELDS_INFO ORDERS|STATUS]');
      var Pic: string:= Status.Replace('FIELD_KIND=2', 'FIELD_KIND=10').Replace('ISCALCULATED=true', 'ISCALCULATED=false')
        .Replace('[DL_FIELDS_INFO ORDERS|STATUS]', '[DL_FIELDS_INFO ORDERS|PIC]');
      GBase:= AddRecords(T, 'DL_FIELDS_INFO', [Pic]);
      var Qty: string:= GridRecord('GridViewQTY', 'QTY', 0, 'TcxCurrencyEditProperties', ['Properties.DisplayFormat = ''0.00''', 'Properties.Nullable = False']);
      var Sta: string:= GridRecord('GridViewSTATUS', 'STATUS', 1, 'TcxComboBoxProperties', ['Properties.Items.Strings = (', '  ''one''', '  ''it''#39''s two'')']);
      var Gone: string:= GridRecord('colGone', 'NOTE', 2, 'TcxTextEditProperties', []);
      var Plain: string:= GridRecord('colNoEditor', 'NOTE', 3, '', []);
      GY:= NewRepo(pSeq, 'y', [Qty, Sta, Gone, Plain], GBase);
      var Dummy: string;
      SectionE1E2(pSeq, Dummy);
      var Forms: string;
      SectionE3E4E5(pSeq, Forms);
      SectionE6E7(pSeq, Sta);
      SectionE8E9(pSeq, Status);
    except
      on E: Exception do
        pSeq.Add(False, 'ABORT: ' + E.Message, True);
    end;
  finally
    GLatin.Free;
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3v156gcw');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V156GcwTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V156GcwTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V156GcwTest.T4e3V156GcwCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V156GcwCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V156GcwTest);

end.