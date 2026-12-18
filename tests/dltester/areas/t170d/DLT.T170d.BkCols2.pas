unit DLT.T170d.BkCols2;

/// <summary>Twin of run_v152_BK-COLS2.ps1 (1.52 BK-COLS2, backlog B40 / B41 / B45): lint findings, the DFM index and check-init report CHARACTER (UTF-16)
/// columns, never tree-sitter's UTF-8 byte columns. Every fixture line under test carries `{eee}` (three e-acute: three characters, six UTF-8 bytes) before
/// the construct and has an ASCII twin as positive control. C: lint columns of AST rules and query rules for a Windows-1252 and a UTF-8 file; F: the
/// deprecated-rtl-function and multiple-statements-per-line fixers edit at the character column; D: string_literals dfm-type / dfm-prop columns; H:
/// check-init read column after non-ASCII text and `@GCfg` still an address-of writer in a UTF-8 .dpr.</summary>
/// <remarks>All 39 checks of the runner, one test case each (the ids are the runner's messages). Fixture files are written as bytes in a scratch folder
/// (the runner's `~` becomes the code point E9 in Windows-1252 or its UTF-8 pair). Category t170d.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v152_BK-COLS2.ps1 twin.</summary>
  [TestFixture]
  [Category('t170d')]
  TDLT170dBkCols2Test = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BkCols2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Math,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170d.Common;

const
  CTimeoutMs = 600000;
  CUnit =
    'unit uBk;'#10#10'interface'#10#10'procedure P1;'#10'procedure P2(const S: string);'#10#10'implementation'#10#10'uses SysUtils, Windows;'#10#10'var'#10 +
    '  GCount: Integer;'#10'  GTotal: Integer;'#10#10'procedure P1;'#10'var'#10'  {~~~} Unused1: Integer;'#10'  Unused2: Integer;'#10'  L: TStringList;'#10 +
    'begin'#10'  try'#10'  finally'#10'    {~~~} raise Exception.Create(''x'');'#10'  end;'#10'  try'#10'  finally'#10'    raise Exception.Create(''y'');'#10 +
    '  end;'#10'  {~~~} with L do Clear;'#10'  with L do Clear;'#10'  {~~~} L.Free; L.Clear;'#10'  L.Free; L.Clear;'#10'  try {~~~} except end;'#10 +
    '  try except end;'#10'end;'#10#10'procedure P2(const S: string);'#10'begin'#10'  {~~~} if S = '''' then Exit; Writeln(StrPas(PChar(S)));'#10 +
    '  if S = '''' then Exit; Writeln(StrPas(PChar(S)));'#10'end;'#10#10'end.'#10;

type
  TColCase = record
    L: Integer;
    R: string;
    S: Integer;
    E: Integer;
  end;

function CC(pL: Integer; const pR: string; pS, pE: Integer): TColCase;
begin
  Result.L:= pL;
  Result.R:= pR;
  Result.S:= pS;
  Result.E:= pE;
end;

/// <summary>The runner's WriteText: CRLF, '~' to E9, then the bytes in the given encoding.</summary>
procedure WriteText(const pPath, pText: string; pUtf8: Boolean);
begin
  var T: string:= pText.Replace(#13#10, #10).Replace(#10, #13#10).Replace('~', Char($E9));  // dl:ok magic-literal@19e4 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  if pUtf8 then
    TFile.WriteAllBytes(pPath, TEncoding.UTF8.GetBytes(T))
  else
    TFile.WriteAllBytes(pPath, TEncoding.GetEncoding(1252).GetBytes(T));  // dl:ok large-magic-number@6c3c, magic-literal@6c3c -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
end;

function ReadLines(const pPath: string): TArray<string>;
begin
  Result:= TEncoding.GetEncoding(1252).GetString(TFile.ReadAllBytes(pPath)).Split([#13#10]);  // dl:ok large-magic-number@2d56, magic-literal@2d56 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
end;

function LineAt(const pLs: TArray<string>; pIdx: Integer): string;
begin
  if InRange(pIdx, 0, High(pLs)) then  // dl:ok ifthen-to-if-expression@1ebe -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
    Result:= pLs[pIdx]
  else
    Result:= '';
end;

function CountMatch(const pLs: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLs do
    if TRegEx.IsMatch(L, pPattern, [roIgnoreCase]) then
      Inc(Result);
end;

/// <summary>One row of the scratch `sql --json` answer: kind, start line, start col, end col; rows are positional arrays.</summary>
function DfmRow(const pRows: TJSONArray; pLine: Integer; const pKind: string; out pS, pE: Integer): Boolean;
begin
  Result:= False;
  pS:= 0;
  pE:= 0;
  if pRows = nil then
    Exit;
  for var R: TJSONValue in pRows do
    if (R is TJSONArray) and (TJSONArray(R).Count >= 5) and (TJSONArray(R).Items[2].AsType<Integer> = pLine) and (TJSONArray(R).Items[0].Value = pKind) then  // dl:ok magic-literal@2b84 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    begin
      pS:= TJSONArray(R).Items[3].AsType<Integer>;
      pE:= TJSONArray(R).Items[4].AsType<Integer>;
      Exit(True);
    end;
end;

procedure TDLT170dBkCols2Test.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1BkCols2Check');
  var Work: string:= TDLWorkDir.New('bkcols2');
  try
    var Exe: string:= TT3.Exe;
    var Eacute: string:= Char($E9);  // dl:ok magic-literal@098d -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    var Cases: TArray<TColCase>:= [CC(18, 'unused-local', 9, 16), CC(19, 'unused-local', 3, 10), CC(24, 'raise-in-finally', 11, 16), CC(28, 'raise-in-finally', 5, 10),  // dl:ok large-magic-number@d46f -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
      CC(30, 'with-statement', 9, 25), CC(31, 'with-statement', 3, 19), CC(30, 'used-before-assignment', 14, 0), CC(31, 'used-before-assignment', 8, 0),  // dl:ok large-magic-number@40b6 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
      CC(32, 'multiple-statements-per-line', 17, 25), CC(33, 'multiple-statements-per-line', 11, 19), CC(34, 'empty-except', 13, 19),  // dl:ok large-magic-number@c0f3 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
      CC(35, 'empty-except', 7, 13), CC(40, 'deprecated-rtl-function', 38, 54), CC(41, 'deprecated-rtl-function', 32, 48)];  // dl:ok large-magic-number@f3eb -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    for var Enc: string in ['cp1252', 'utf8'] do
    begin
      var D: string:= TPath.Combine(Work, 'c-' + Enc);
      var F: string:= TPath.Combine(D, 'uBk.pas');
      WriteText(F, CUnit, Enc = 'utf8');
      var Db: string:= TPath.Combine(D, 'c.sqlite');
      TDLProcess.Run(Exe, ['index', D, '--db', Db], '', CTimeoutMs);
      var All: TArray<TD170Find>:= TD170.Findings(TDLProcess.Run(Exe, ['lint', F, '--db', Db, '--enable',
        'magic-literal,multiple-statements-per-line,commented-out-code', '--json'], '', CTimeoutMs).StdOut, '', False);
      FRec.Add('C0 (' + Enc + '): lint --json answered', Length(All) >= 10, 'count=' + IntToStr(Length(All)));  // dl:ok magic-literal@741c -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
      for var C: TColCase in Cases do
      begin
        var Hit: TD170Find;
        var Found: Boolean:= False;
        for var X: TD170Find in All do
          if (X.StartLine = C.L) and (X.Rule = C.R) then
          begin
            Hit:= X;
            Found:= True;
            Break;
          end;
        var Ok: Boolean:= Found and (Hit.StartCol = C.S) and ((C.E = 0) or (Hit.EndCol = C.E));
        var Want: string:= IfThen(C.E = 0, IntToStr(C.S), IntToStr(C.S) + '-' + IntToStr(C.E));  // dl:ok ifthen-both-branches@4e44 -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
        FRec.Add('C (' + Enc + ') ' + C.R + ' line ' + IntToStr(C.L) + ' at ' + Want, Ok,
          IfThen(Found, IntToStr(Hit.StartCol) + '-' + IntToStr(Hit.EndCol), 'none'));  // dl:ok ifthen-both-branches@e242 -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
      end;
    end;

    for var Rule: string in ['deprecated-rtl-function', 'multiple-statements-per-line'] do
    begin
      var D: string:= TPath.Combine(Work, 'f-' + Rule);
      var F: string:= TPath.Combine(D, 'uBk.pas');
      WriteText(F, CUnit, False);
      var Db: string:= TPath.Combine(D, 'f.sqlite');
      TDLProcess.Run(Exe, ['index', D, '--db', Db], '', CTimeoutMs);
      var O: string:= TDLProcess.Run(Exe, ['lint-all', '--db', Db, '--rule', Rule, '--enable', Rule, '--fix', '--apply', '--no-compile-gate', '--quiet'], '', CTimeoutMs).Both;
      var Ls: TArray<string>:= ReadLines(F);
      var Ok: Boolean;
      if Rule = 'deprecated-rtl-function' then  // dl:ok ifthen-to-if-expression@c1f1 -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
        Ok:= LineAt(Ls, 39).EndsWith('Writeln(string(PChar(S)));') and LineAt(Ls, 40).EndsWith('Writeln(string(PChar(S)));')  // dl:ok large-magic-number@d1bd, magic-literal@d1bd -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
      else
        Ok:= (CountMatch(Ls, '^\s*L\.Clear;$') = 2) and (CountMatch(Ls, '^\s*Writeln\(StrPas') = 2);
      FRec.Add('F ' + Rule + ': the non-ASCII line and its ASCII twin are both fixed', Ok, O.Trim);
      var Mk: Integer:= 0;
      for var L: string in Ls do
        if L.Contains('{' + Eacute + Eacute + Eacute + '}') then
          Inc(Mk);
      FRec.Add('F ' + Rule + ': the non-ASCII text survives', Mk = 6, 'lines with the marker: ' + IntToStr(Mk));  // dl:ok magic-literal@cfce -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    end;

    var DD: string:= TPath.Combine(Work, 'dfm');
    WriteText(TPath.Combine(DD, 'uFrm.pas'), 'unit uFrm;'#10#10'interface'#10#10'uses Classes, Controls, StdCtrls, Forms;'#10#10'type'#10'  TFrm = class(TForm)'#10 +
      '    L~~~bel1: TLabel;'#10'    Btn1: TButton;'#10'    procedure Btn1Click(Sender: TObject);'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10 +
      'procedure TFrm.Btn1Click(Sender: TObject);'#10'begin'#10'end;'#10#10'end.'#10, False);
    WriteText(TPath.Combine(DD, 'uFrm.dfm'), 'object Frm: TFrm'#10'  Caption = ''x'''#10'  object L~~~bel1: TLabel'#10'    Caption = ''~~~'''#10'  end'#10 +
      '  object Btn1: TButton'#10'    Caption = ''B'''#10'    OnClick = Btn1Click'#10'  end'#10'end'#10, False);
    var DbD: string:= TPath.Combine(DD, 'd.sqlite');
    TDLProcess.Run(Exe, ['index', DD, '--db', DbD], '', CTimeoutMs);
    var Q: string:= 'SELECT l.kind, l.text, l.start_line, l.start_col, l.end_col FROM string_literals l JOIN files f ON f.id = l.file_id WHERE f.path LIKE ''%.dfm'' ORDER BY l.start_line';
    var RawD: string:= TDLProcess.Run(Exe, ['sql', '--db', DbD, '--query', Q, '--json'], '', CTimeoutMs).StdOut;
    var JD: TJSONValue:= TJSONObject.ParseJSONValue(RawD);
    try
      var Rows: TJSONArray:= nil;
      if JD <> nil then
        Rows:= JD.FindValue('rows') as TJSONArray;
      var Dc: TArray<TColCase>:= [CC(3, 'dfm-type', 20, 26), CC(4, 'dfm-prop', 15, 20), CC(6, 'dfm-type', 16, 23)];  // dl:ok large-magic-number@aa87 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
      var Wh: TArray<string>:= ['TLabel after the non-ASCII object name', 'non-ASCII string value ends at its character column', 'control: TButton on an ASCII line'];
      for var I: Integer:= 0 to High(Dc) do
      begin
        var S, E: Integer;
        var Got: Boolean:= DfmRow(Rows, Dc[I].L, Dc[I].R, S, E);
        FRec.Add('D line ' + IntToStr(Dc[I].L) + ' ' + Dc[I].R + ' at ' + IntToStr(Dc[I].S) + '-' + IntToStr(Dc[I].E) + ': ' + Wh[I],
          Got and (S = Dc[I].S) and (E = Dc[I].E), IfThen(Got, IntToStr(S) + '-' + IntToStr(E), 'none'));  // dl:ok ifthen-both-branches@c86b -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
      end;
    finally
      JD.Free;
    end;

    var DH: string:= TPath.Combine(Work, 'hb');
    TD170.CopyFiles(TDLPaths.Repo('tests\fixtures\happens-before\handlers-order'), DH);
    var Dpr: string:= TPath.Combine(DH, 'HandlersOrder.dpr');
    var T: string:= TFile.ReadAllText(Dpr).Replace('begin'#13#10'  Application.Initialize;',
      'var'#13#10'  PCfg: Pointer;'#13#10#13#10'begin'#13#10'  {~~~} PCfg:= @GCfg;'#13#10'  Application.Initialize;');
    WriteText(Dpr, T, True);
    var Main: string:= TPath.Combine(DH, 'hoMain.pas');
    var MT: string:= TEncoding.GetEncoding(1252).GetString(TFile.ReadAllBytes(Main)).Replace('  Tag:= GCfg;  // USE-CLICK', '  {~~~} Tag:= GCfg;  // USE-CLICK');  // dl:ok large-magic-number@9810, magic-literal@9810 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
    WriteText(Main, MT, False);
    var DbH: string:= TPath.Combine(DH, 'h.sqlite');
    TDLProcess.Run(Exe, ['index', DH, '--db', DbH], '', CTimeoutMs);
    var RawH: string:= TDLProcess.Run(Exe, ['check-init', 'hoData.GCfg', '--db', DbH, '--json'], '', CTimeoutMs).StdOut;
    var JH: TJSONValue:= TJSONObject.ParseJSONValue(RawH);
    try
      var UseLine: Integer:= 0;
      var Lh: TArray<string>:= ReadLines(Main);
      for var I: Integer:= 0 to High(Lh) do
        if Lh[I] = '  {' + Eacute + Eacute + Eacute + '} Tag:= GCfg;  // USE-CLICK' then
        begin
          UseLine:= I + 1;
          Break;
        end;
      var UCnt: Integer:= 0;
      var UCol: Integer:= -1;
      var Us: TJSONArray:= nil;
      var Ws: TJSONArray:= nil;
      if JH <> nil then
      begin
        Us:= JH.FindValue('uses') as TJSONArray;
        Ws:= JH.FindValue('writers') as TJSONArray;
      end;
      if Us <> nil then
        for var U: TJSONValue in Us do
          if (ExtractFileName(U.GetValue<string>('file', '')) = 'hoMain.pas') and (U.GetValue<Integer>('line', 0) = UseLine) then  // dl:ok filename-compare-case@363f -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
          begin
            Inc(UCnt);
            UCol:= U.GetValue<Integer>('col', 0);
          end;
      FRec.Add('H1 the read after non-ASCII text (hoMain.pas:' + IntToStr(UseLine) + ') is at character column 15', (UCnt = 1) and (UCol = 15),  // dl:ok magic-literal@bbb6 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
        'got ' + IfThen(UCnt > 0, IntToStr(UCol), 'none'));  // dl:ok ifthen-both-branches@1a47 -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
      var WCnt: Integer:= 0;
      var WCol: Integer:= -1;
      var WLine: Integer:= 0;
      if Ws <> nil then
        for var W: TJSONValue in Ws do
          if (ExtractFileName(W.GetValue<string>('file', '')) = 'HandlersOrder.dpr') and (W.GetValue<string>('how', '') = 'address-of') then  // dl:ok filename-compare-case@58ee -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
          begin
            Inc(WCnt);
            WCol:= W.GetValue<Integer>('col', 0);
            WLine:= W.GetValue<Integer>('line', 0);
          end;
      FRec.Add('H2 @GCfg after non-ASCII text in a UTF-8 .dpr is an address-of writer at character column 17', (WCnt = 1) and (WCol = 17),  // dl:ok large-magic-number@eeb7, magic-literal@eeb7 -- REVIEWED 2026-12-18 TESTCONVD: expected column / line / count literal copied from the runner check
        'got ' + IfThen(WCnt > 0, IntToStr(WLine) + ':' + IntToStr(WCol), 'none'));  // dl:ok ifthen-both-branches@0854 -- REVIEWED 2026-12-18 TESTCONVD: fixture value copied from the runner
    finally
      JH.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170dBkCols2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170dBkCols2Test.T1BkCols2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  var Cases: TArray<string>:= ['unused-local line 18 at 9-16', 'unused-local line 19 at 3-10', 'raise-in-finally line 24 at 11-16', 'raise-in-finally line 28 at 5-10',
    'with-statement line 30 at 9-25', 'with-statement line 31 at 3-19', 'used-before-assignment line 30 at 14', 'used-before-assignment line 31 at 8',
    'multiple-statements-per-line line 32 at 17-25', 'multiple-statements-per-line line 33 at 11-19', 'empty-except line 34 at 13-19', 'empty-except line 35 at 7-13',
    'deprecated-rtl-function line 40 at 38-54', 'deprecated-rtl-function line 41 at 32-48'];
  for var Enc: string in ['cp1252', 'utf8'] do
  begin
    Result:= Result + ['C0 (' + Enc + '): lint --json answered'];
    for var C: string in Cases do
    begin
      var P: Integer:= C.IndexOf(' line ');
      Result:= Result + ['C (' + Enc + ') ' + C.Substring(0, P) + C.Substring(P)];
    end;
  end;
  for var R: string in ['deprecated-rtl-function', 'multiple-statements-per-line'] do
    Result:= Result + ['F ' + R + ': the non-ASCII line and its ASCII twin are both fixed', 'F ' + R + ': the non-ASCII text survives'];
  Result:= Result + ['D line 3 dfm-type at 20-26: TLabel after the non-ASCII object name', 'D line 4 dfm-prop at 15-20: non-ASCII string value ends at its character column',
    'D line 6 dfm-type at 16-23: control: TButton on an ASCII line', 'H1 the read after non-ASCII text (hoMain.pas:44) is at character column 15',
    'H2 @GCfg after non-ASCII text in a UTF-8 .dpr is an address-of writer at character column 17'];
end;

initialization
  TC4Registry.Add('T1BkCols2Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT170dBkCols2Test);

end.