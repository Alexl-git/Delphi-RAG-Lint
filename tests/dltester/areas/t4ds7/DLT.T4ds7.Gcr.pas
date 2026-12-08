unit DLT.T4ds7.Gcr;

/// <summary>Twin of run_v156_GCR.ps1: repo read-dfm reads the in-place editor of a grid column (PropertiesClassName and the Properties.* lines) into DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME / PROPERTIES; proven on bytes: the stored row, read back through repo backup, is compared with the lines cut from the DFM file itself (dry run, apply, second read, DFM change, backup/restore round trip, binary DFM, schema-4 repository).</summary>
/// <remarks>All 22 checks (1:1). Scratch repositories and a scratch copy of tests\fixtures\v156\GCR\uEditors.dfm; R7 converts a copy with Delphi's convert.exe (a plain converter, no compiler). Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_GCR.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7GcrTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GcrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  System.Generics.Collections,
  System.RegularExpressions;

type
  /// <summary>A repo-verb result: exit code and merged output with LF line ends (the runner joins the output lines with LF).</summary>
  TGcrOut = record
    Code: Integer;
    Out: string;
    function Has(const pText: string): Boolean;
  end;

  /// <summary>The state of one run: the scratch folder, the DFM and the repository under test.</summary>
  TGcrRun = class
  strict private
    FFx: TC4Fx;
    FDfm: string;  // dl:ok field-could-be-local@1e6c -- REVIEWED 2026-12-06 DTEST4D: state kept as fields like the runner script variables it mirrors
    FX: string;  // dl:ok field-could-be-local@2ae9 -- REVIEWED 2026-12-06 DTEST4D: state kept as fields like the runner script variables it mirrors
    function Run(const pArgs: array of string): TGcrOut;
    function Dfm(const pMore: array of string; const pDfm, pRepo: string): TGcrOut;
    function Stored(const pRepo, pKey: string): TDictionary<string, string>;
    function DfmLines(const pFile, pColumn: string): string;
  public
    /// <summary>Runs the whole script.</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pFx">The scratch folder.</param>
    procedure Go(pRec: TC4Rec; pFx: TC4Fx);
  end;

function TGcrOut.Has(const pText: string): Boolean;
begin
  Result:= Out.Contains(pText);
end;

function TGcrRun.Run(const pArgs: array of string): TGcrOut;
begin
  var R: TDLProcResult:= TT3.Go(FFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Out:= R.Both.Replace(#13#10, #10);
end;

function TGcrRun.Dfm(const pMore: array of string; const pDfm, pRepo: string): TGcrOut;
begin
  var A: TArray<string>:= ['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'dfm-to-repo'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Run(A);
end;

function TGcrRun.Stored(const pRepo, pKey: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  var Bk: string:= FFx.P('bk-' + TGuid.NewGuid.ToString.Substring(1, 8) + '.txt');  // dl:ok magic-literal@9395 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  Run(['repo', 'backup', '--repo', pRepo, '--output', Bk]);
  var T: string:= TFile.ReadAllText(Bk, TEncoding.UTF8);
  var Head: string:= '[DL_GRID_COLUMNS ' + pKey + ']'#13#10;
  var I: Integer:= T.IndexOf(Head);
  if I < 0 then
    Exit;
  Result.AddOrSetValue('#found', '1');
  var Name: string:= '';
  for var Line: string in TRegEx.Split(T.Substring(I + Head.Length), '\r\n') do
  begin
    if (Line = '') or Line.StartsWith('[') or Line.StartsWith('#') then
      Break;
    if Line.StartsWith(' |') then
    begin
      var Part: string:= Line.Substring(2);
      var Cr: Boolean:= Part.EndsWith('\r');
      if Cr then
        Part:= Part.Substring(0, Part.Length - 2);
      var Cur: string;
      Result.TryGetValue(Name, Cur);
      Result.AddOrSetValue(Name, Cur + Part.Replace('\\', '\') + (if Cr then #13#10 else ''));
    end
    else if Line.EndsWith(':') and not Line.Contains('=') then
    begin
      Name:= Line.TrimRight([':']);
      Result.AddOrSetValue(Name, '');
    end
    else
    begin
      var P: Integer:= Line.IndexOf('=');
      Result.AddOrSetValue(Line.Substring(0, P), Line.Substring(P + 1));
    end;
  end;
end;

function TGcrRun.DfmLines(const pFile, pColumn: string): string;  // dl:ok method-could-be-static@746e -- REVIEWED 2026-12-06 DTEST4D: helper kept beside the run state like the runner function it mirrors
begin
  var Out: TArray<string>:= nil;
  var InCol: Boolean:= False;
  var Take: Boolean:= False;
  for var L: string in TRegEx.Split(TFile.ReadAllText(pFile, TEncoding.ANSI), '\r\n') do
  begin
    if TRegEx.IsMatch(L, '^      object ' + pColumn + ': ') then
    begin
      InCol:= True;
      Continue;
    end;
    if not InCol then
      Continue;
    if L = '      end' then
      Break;
    if TRegEx.IsMatch(L, '^        \S') then
      Take:= L.StartsWith('        Properties.');
    if Take then
      Out:= Out + [L.Substring(8)];  // dl:ok magic-literal@7298 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  end;
  Result:= string.Join(#13#10, Out);
end;

procedure TGcrRun.Go(pRec: TC4Rec; pFx: TC4Fx);  // dl:ok cyclomatic-complexity@4bca -- REVIEWED 2026-12-06 DTEST4D: straight transcription of the runner script body, one check per branch, kept 1:1 for review against the runner
const
  CKey = 'frmEditors|view1|';
  CIns = '] insert DL_GRID_COLUMNS frmEditors|view1|';
  CUpd = '] update DL_GRID_COLUMNS frmEditors|view1|';
  CNone = 'direction dfm-to-repo, 0 changes, 0 blocked, 0 unchecked';
begin
  var FRec: TC4Rec:= pRec;
  FFx:= pFx;
  FDfm:= FFx.P('uEditors.dfm');
  TFile.Copy(TDLPaths.Repo('tests\fixtures\v156\GCR\uEditors.dfm'), FDfm);
  FX:= FFx.P('x.dlrepo');
  Run(['repo', 'init', '--repo', FX]);
  var WantStatus: string:= DfmLines(FDfm, 'colStatus');
  var WantKind: string:= DfmLines(FDfm, 'colKind');
  var WantPrice: string:= DfmLines(FDfm, 'colPrice');
  FRec.Add('R0 the fixture lines were cut: a collection, a string list, a continued string with its trailing blank',
    (Length(TRegEx.Split(WantStatus, '\r\n')) = 12) and WantStatus.StartsWith('Properties.Alignment.Horz = taCenter') and WantStatus.EndsWith('Properties.OnChange = colStatusPropertiesChange') and WantKind.EndsWith('  ''Two'')') and WantPrice.StartsWith('Properties.DisplayFormat = '#13#10'  ''#,##0.00') and WantPrice.EndsWith('Properties.Nullable = False'),  // dl:ok boolean-expression-complexity@bb5d, magic-literal@bb5d -- REVIEWED 2026-12-06 DTEST4D: conjunction copied 1:1 from the runner check expression; REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    WantStatus + #10'--'#10 + WantKind + #10'--'#10 + WantPrice);
  // R1 dry run
  var R: TGcrOut:= Dfm([], FDfm, FX);
  FRec.Add('R1a a column without an editor names neither', (R.Code = 0) and R.Has(CIns + 'colQty:  -> TABLE_NAME=ORDERS; FIELD_NAME=QTY; COLUMN_INDEX=0'#10), R.Out);
  FRec.Add('R1b class and lines in the insert', R.Has(CIns + 'colKind:  -> TABLE_NAME=ORDERS; FIELD_NAME=KIND; COLUMN_INDEX=2; PROPERTIES_CLASS_NAME=TcxComboBoxProperties; PROPERTIES=Properties.DropDownListStyle = lsFixedList\r\nProperties.Items.Strings = (\r\n  ''One''\r\n  ''Two'')'#10), R.Out);
  FRec.Add('R1c a class without lines; lines without a class', R.Has(CIns + 'colDone:  -> TABLE_NAME=ORDERS; FIELD_NAME=DONE; COLUMN_INDEX=4; PROPERTIES_CLASS_NAME=TcxCheckBoxProperties'#10) and R.Has(CIns + 'colNote:  -> TABLE_NAME=ORDERS; FIELD_NAME=NOTE; COLUMN_INDEX=5; PROPERTIES=Properties.ReadOnly = True'#10), R.Out);
  var S: TDictionary<string, string>:= Stored(FX, CKey + 'colKind');
  try
    FRec.Add('R1d nothing written by a dry run', not S.ContainsKey('#found'));
  finally
    S.Free;
  end;
  // R2 apply
  R:= Dfm(['--apply'], FDfm, FX);
  FRec.Add('R2a apply', (R.Code = 0) and R.Has('applied: '), R.Out);
  var V: string;
  S:= Stored(FX, CKey + 'colStatus');
  try
    S.TryGetValue('PROPERTIES', V);  // dl:ok ignored-must-use-result@19c7 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    FRec.Add('R2b colStatus: class, and the collection lines as the DFM has them', (S['PROPERTIES_CLASS_NAME'] = 'TcxImageComboBoxProperties') and (V = WantStatus) and V.Contains('    Description = ''It''#39''s closed'''#13#10) and V.Contains(#13#10'  end>'#13#10), '[' + V + ']');
  finally
    S.Free;
  end;
  S:= Stored(FX, CKey + 'colKind');
  try
    S.TryGetValue('PROPERTIES', V);  // dl:ok ignored-must-use-result@19c7 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    FRec.Add('R2c colKind: the string list', (S['PROPERTIES_CLASS_NAME'] = 'TcxComboBoxProperties') and (V = WantKind), '[' + V + ']');
  finally
    S.Free;
  end;
  S:= Stored(FX, CKey + 'colPrice');
  try
    S.TryGetValue('PROPERTIES', V);  // dl:ok ignored-must-use-result@19c7 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    FRec.Add('R2d colPrice: a string continued over lines, the blank after "=" kept; Options.Editing is not an editor line', (S['PROPERTIES_CLASS_NAME'] = 'TcxCurrencyEditProperties') and (V = WantPrice) and not V.Contains('Options'), '[' + V + ']');
  finally
    S.Free;
  end;
  S:= Stored(FX, CKey + 'colDone');
  try
    FRec.Add('R2e colDone: a class, PROPERTIES NULL', (S['PROPERTIES_CLASS_NAME'] = 'TcxCheckBoxProperties') and not S.ContainsKey('PROPERTIES'));
  finally
    S.Free;
  end;
  S:= Stored(FX, CKey + 'colNote');
  try
    S.TryGetValue('PROPERTIES', V);  // dl:ok ignored-must-use-result@19c7 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    FRec.Add('R2f colNote: lines, PROPERTIES_CLASS_NAME NULL', (V = 'Properties.ReadOnly = True') and not S.ContainsKey('PROPERTIES_CLASS_NAME'));
  finally
    S.Free;
  end;
  S:= Stored(FX, CKey + 'colQty');
  try
    S.TryGetValue('COLUMN_INDEX', V);  // dl:ok ignored-must-use-result@5c84 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    FRec.Add('R2g colQty: no editor, both NULL', S.ContainsKey('#found') and (V = '0') and not S.ContainsKey('PROPERTIES') and not S.ContainsKey('PROPERTIES_CLASS_NAME'));
  finally
    S.Free;
  end;
  S:= Stored(FX, 'frmEditors|band1|bandQty');
  try
    S.TryGetValue('PROPERTIES', V);  // dl:ok ignored-must-use-result@19c7 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    FRec.Add('R2h a banded column: stored too; Position.BandIndex is not an editor line', (S['PROPERTIES_CLASS_NAME'] = 'TcxSpinEditProperties') and (V = 'Properties.MaxValue = 99.000000000000000000'));
  finally
    S.Free;
  end;
  // R3
  R:= Dfm([], FDfm, FX);
  FRec.Add('R3 a second read has no change', R.Has(CNone), R.Out);
  // R4 the DFM changes
  var T: string:= TFile.ReadAllText(FDfm, TEncoding.ANSI);
  var T2: string:= T.Replace('            Description = ''Open''', '            Description = ''Opened''').Replace('        PropertiesClassName = ''TcxCheckBoxProperties'''#13#10, '').Replace('        DataBinding.FieldName = ''Qty'''#13#10'        Width = 40', '        DataBinding.FieldName = ''Qty'''#13#10'        PropertiesClassName = ''TcxSpinEditProperties'''#13#10'        Properties.MinValue = 1.000000000000000000'#13#10'        Width = 40');
  FRec.Add('R4_0 the DFM was edited in three places', (T2 <> T) and T2.Contains('''Opened''') and not T2.Contains('TcxCheckBoxProperties') and T2.Contains('Properties.MinValue'));
  TFile.WriteAllText(FDfm, T2, TEncoding.ASCII);
  R:= Dfm([], FDfm, FX);
  FRec.Add('R4a four updates, nothing else', R.Has('direction dfm-to-repo, 4 changes, 0 blocked, 0 unchecked') and R.Has(CUpd + 'colQty PROPERTIES_CLASS_NAME:  -> TcxSpinEditProperties'#10) and R.Has(CUpd + 'colQty PROPERTIES:  -> Properties.MinValue = 1.000000000000000000'#10) and R.Has(CUpd + 'colDone PROPERTIES_CLASS_NAME: TcxCheckBoxProperties -> '#10) and TRegEx.IsMatch(R.Out, '(?m)^\[\d+\] update DL_GRID_COLUMNS frmEditors\|view1\|colStatus PROPERTIES: Properties\.Alignment\.Horz = taCenter\\r\\n.*''Open''.* -> Properties\.Alignment\.Horz = taCenter\\r\\n.*''Opened'''), R.Out);
  R:= Dfm(['--apply'], FDfm, FX);
  var Ss: TDictionary<string, string>:= Stored(FX, CKey + 'colStatus');
  var Dd: TDictionary<string, string>:= Stored(FX, CKey + 'colDone');
  var Q: TDictionary<string, string>:= Stored(FX, CKey + 'colQty');
  try
    var Ps, Pq, Qi: string;
    Ss.TryGetValue('PROPERTIES', Ps);  // dl:ok ignored-must-use-result@4528 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    Q.TryGetValue('PROPERTIES', Pq);  // dl:ok ignored-must-use-result@cabb -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    Q.TryGetValue('COLUMN_INDEX', Qi);  // dl:ok ignored-must-use-result@fc7d -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    FRec.Add('R4b applied: the stored rows follow the file', (R.Code = 0) and R.Has('applied: 4 changes') and (Ps = DfmLines(FDfm, 'colStatus')) and Ps.Contains('''Opened''') and Dd.ContainsKey('#found') and not Dd.ContainsKey('PROPERTIES_CLASS_NAME') and (Q['PROPERTIES_CLASS_NAME'] = 'TcxSpinEditProperties') and (Pq = 'Properties.MinValue = 1.000000000000000000') and (Qi = '0'), R.Out);  // dl:ok boolean-expression-complexity@fea5 -- REVIEWED 2026-12-06 DTEST4D: conjunction copied 1:1 from the runner check expression
  finally
    Q.Free;
    Dd.Free;
    Ss.Free;
  end;
  R:= Dfm([], FDfm, FX);
  FRec.Add('R4c and then no change', R.Has(CNone), R.Out);
  // R5 text backup round trip
  var Bk: string:= FFx.P('round.txt');
  var Y: string:= FFx.P('y.dlrepo');
  Run(['repo', 'backup', '--repo', FX, '--output', Bk]);
  var Rr: TGcrOut:= Run(['repo', 'restore', '--repo', Y, '--in', Bk]);
  R:= Dfm([], FDfm, Y);
  FRec.Add('R5 backup -> restore -> read: no change', (Rr.Code = 0) and R.Has(CNone), Rr.Out + #10 + R.Out);
  // R7 a binary DFM (Delphi's convert.exe)
  TDirectory.CreateDirectory(FFx.P('bin'));
  var Bdfm: string:= FFx.P('bin\uEditors.dfm');
  TFile.Copy(FDfm, Bdfm);
  TDLProcess.Run('C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\convert.exe', ['-b', '-i', Bdfm], '', 120000);  // dl:ok large-magic-number@907b, hardcoded-absolute-path@907b -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check; REVIEWED 2026-12-06 DTEST4D: path copied from the runner: a control input or a tool location, never created or written
  var First: Integer:= TFile.ReadAllBytes(Bdfm)[0];
  var Z: string:= FFx.P('z.dlrepo');
  Run(['repo', 'init', '--repo', Z]);
  R:= Dfm(['--apply'], Bdfm, Z);
  var Sz: TDictionary<string, string>:= Stored(Z, CKey + 'colStatus');
  var Pz: TDictionary<string, string>:= Stored(Z, CKey + 'colPrice');
  try
    var Vs, Vp: string;
    Sz.TryGetValue('PROPERTIES', Vs);  // dl:ok ignored-must-use-result@a944 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    Pz.TryGetValue('PROPERTIES', Vp);  // dl:ok ignored-must-use-result@3a93 -- REVIEWED 2026-12-06 DTEST4D: setup step whose result the runner discards (null assignment): the following check reads the outcome
    FRec.Add('R7 a binary DFM: the stored lines are those of its text form', ((First = $FF) or (First = $54)) and (R.Code = 0) and (Sz['PROPERTIES_CLASS_NAME'] = 'TcxImageComboBoxProperties') and (Vs = DfmLines(FDfm, 'colStatus')) and (Vp = WantPrice), 'first byte ' + IntToStr(First) + #10 + R.Out);  // dl:ok boolean-expression-complexity@a508, magic-literal@a508 -- REVIEWED 2026-12-06 DTEST4D: conjunction copied 1:1 from the runner check expression; REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  finally
    Pz.Free;
    Sz.Free;
  end;
  // R6 a schema-4 repository
  var V4: string:= FFx.P('v4.dlrepo');
  Rr:= Run(['repo', 'restore', '--repo', V4, '--in', TDLPaths.Repo('tests\fixtures\fieldrepo\xtable\xtable_v4.txt')]);
  R:= Dfm([], FDfm, V4);
  FRec.Add('R6a schema 4: the columns are planned without the editor, and the run says why', (Rr.Code = 0) and (R.Code = 0) and R.Has(CIns + 'colKind:  -> TABLE_NAME=ORDERS; FIELD_NAME=KIND; COLUMN_INDEX=2'#10) and not R.Out.Contains('PROPERTIES') and R.Has('warning: the repository is schema 4: the editor properties of 6 grid columns are not read (run repo migrate --apply)'), Rr.Out + #10 + R.Out);
  R:= Dfm(['--apply'], FDfm, V4);
  FRec.Add('R6b schema 4: apply works', (R.Code = 0) and R.Has('applied: '), R.Out);
end;

procedure TDLT4ds7GcrTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7gcr');
  var Run: TGcrRun:= TGcrRun.Create;
  try
    Run.Go(FRec, Fx);
  finally
    Run.Free;
    Fx.Free;
  end;
end;


procedure TDLT4ds7GcrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7GcrTest.T1GcrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GcrCheck', [
    'R0 the fixture lines were cut: a collection, a string list, a continued string with its trailing blank',
    'R1a a column without an editor names neither',
    'R1b class and lines in the insert',
    'R1c a class without lines; lines without a class',
    'R1d nothing written by a dry run',
    'R2a apply',
    'R2b colStatus: class, and the collection lines as the DFM has them',
    'R2c colKind: the string list',
    'R2d colPrice: a string continued over lines, the blank after "=" kept; Options.Editing is not an editor line',
    'R2e colDone: a class, PROPERTIES NULL',
    'R2f colNote: lines, PROPERTIES_CLASS_NAME NULL',
    'R2g colQty: no editor, both NULL',
    'R2h a banded column: stored too; Position.BandIndex is not an editor line',
    'R3 a second read has no change',
    'R4_0 the DFM was edited in three places',
    'R4a four updates, nothing else',
    'R4b applied: the stored rows follow the file',
    'R4c and then no change',
    'R5 backup -> restore -> read: no change',
    'R7 a binary DFM: the stored lines are those of its text form',
    'R6a schema 4: the columns are planned without the editor, and the run says why',
    'R6b schema 4: apply works']);
  TDUnitX.RegisterTestFixture(TDLT4ds7GcrTest);

end.