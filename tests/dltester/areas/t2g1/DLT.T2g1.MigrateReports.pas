unit DLT.T2g1.MigrateReports;

/// <summary>`migrate-reports` (1.56 QENG): the old PowerShell-style COMMAND line of a saved txt report becomes the CLI-style one and
/// everything not unambiguous is left alone and listed; a forms CSV and a chart DOT carry no command line and come out byte-identical
/// (current); each case asserts the four --json lists exactly; second run, --dry-run, a missing path and the usage exits.</summary>
/// <remarks>Twin of tests\autotest\run_migrate_reports.ps1, complete (one test per Check of the runner). The verb needs no index and no
/// project. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_migrate_reports.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1MigrateReportsTest = class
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
    procedure G1MigrateReportsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T2g1.Common;

const
  CRLF = #13#10;
  SENTENCE = 'Who writes this field (drag-lint report who-writes) for Unit1.TForm1.FCount, asked on 2026-10-10 14:32, engine 1.27.0.';
  OLD_CMD = 'COMMAND who-writes -Target "Unit1.TForm1.FCount" -Project "C:\P\App.dproj" -Depth 3';
  NEW_CMD = 'COMMAND who-writes --target "Unit1.TForm1.FCount" --project "C:\P\App.dproj" --depth 3';

/// <summary>The three rows every plain report ends with.</summary>
function ReportRows: TArray<string>;
begin
  Result:= ['CHART who-writes Unit1.TForm1.FCount -- 1 write sites / 1 routines', '  TARGET Unit1.TForm1.FCount @Unit1.pas:12',
    '  TForm1.FormShow @Unit1.pas:40 -- a row that says -Target "x" and must stay as it is'];
end;

/// <summary>A plain report: sentence, command line, rows; every line ended by pEol.</summary>
function Plain(const pCmd: string; const pEol: string = CRLF): string;
begin
  var L: TArray<string>:= [SENTENCE, pCmd];
  Result:= string.Join(pEol, L + ReportRows) + pEol;
end;

/// <summary>A DocInsight-form report around the given command lines.</summary>
function Doc(const pCmdLines: array of string): string;
begin
  var L: TArray<string>:= ['/// <remarks>', '/// ' + SENTENCE];
  for var C: string in pCmdLines do
    L:= L + [C];
  L:= L + ['///', '/// Totals: 1 write sites / 1 routines.', '/// </remarks>'];
  Result:= string.Join(CRLF, L) + CRLF;
end;

/// <summary>Writes UTF-8 text without a BOM; creates the folder.</summary>
procedure PutU(const pPath, pText: string; pBom: Boolean = False);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  var B: TBytes:= TEncoding.UTF8.GetBytes(pText);
  if pBom then
    B:= TEncoding.UTF8.GetPreamble + B;
  TFile.WriteAllBytes(pPath, B);
end;

/// <summary>Hex text of a file's bytes.</summary>
function HexOf(const pPath: string): string;
begin
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  Result:= '';
  for var X: Byte in B do
    Result:= Result + IntToHex(X, 2);  // dl:ok concat-in-loop@c109 -- REVIEWED 2026-12-03 DTEST2g: tiny test-side message / hex text, a handful of iterations
end;

/// <summary>Hex text of a text's UTF-8 bytes.</summary>
function HexOfText(const pText: string; pBom: Boolean = False): string;
begin
  var B: TBytes:= TEncoding.UTF8.GetBytes(pText);
  Result:= (if pBom then 'EFBBBF' else '');
  for var X: Byte in B do
    Result:= Result + IntToHex(X, 2);  // dl:ok concat-in-loop@c109 -- REVIEWED 2026-12-03 DTEST2g: tiny test-side message / hex text, a handful of iterations
end;

/// <summary>Leaf names of the items of one list, sorted, joined by commas.</summary>
function ListOf(pJ: TJSONValue; const pKey: string): string;
begin
  if pJ = nil then
    Exit('<no json>');
  var Names: TList<string>:= TList<string>.Create;
  try
    for var O: TJSONObject in C4Objs(pJ, pKey) do
      Names.Add(TPath.GetFileName(C4Str(O, 'path')));
    Names.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    Result:= string.Join(',', Names.ToArray);
  finally
    Names.Free;
  end;
end;

/// <summary>The reason of the left-alone entry of one leaf.</summary>
function Reason(pJ: TJSONValue; const pLeaf: string): string;
begin
  if pJ = nil then
    Exit('<no json>');
  var N: Integer:= 0;
  Result:= '';
  for var O: TJSONObject in C4Objs(pJ, 'leftAlone') do
    if SameText(TPath.GetFileName(C4Str(O, 'path')), pLeaf) then
    begin
      Inc(N);
      Result:= C4Str(O, 'reason');
    end;
  if N <> 1 then
    Result:= Format('<%d entries>', [N]);
end;

/// <summary>Snapshot of every file under a folder: leaf name to hex.</summary>
function Snap(const pDir: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    Result.AddOrSetValue(TPath.GetFileName(F), HexOf(F));
end;

/// <summary>Names of the files whose bytes differ from a snapshot.</summary>
function Changed(const pDir: string; pBefore: TDictionary<string, string>): string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
  begin
    var H: string;
    if not pBefore.TryGetValue(TPath.GetFileName(F), H) or (H <> HexOf(F)) then
      Result:= Result + (if Result = '' then '' else ',') + TPath.GetFileName(F);
  end;
end;

procedure TDLT2g1MigrateReportsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1migrep');
  try
    var Work: string:= Fx.Work;
    var T: string:= Fx.P('txt');
    PutU(T + '\old.plain.txt', Plain(OLD_CMD));
    PutU(T + '\old.lf.txt', Plain(OLD_CMD, #10));
    PutU(T + '\old.doc.txt', Doc(['/// ' + OLD_CMD]));
    PutU(T + '\auto\old.path.txt', string.Join(CRLF, ['Path between two routines (drag-lint report path) for A.B -> C.D, asked on 2026-10-10 14:32, engine 1.27.0.',
      'COMMAND path -Target "A.B" -To "C.D" -Project "C:\P\App.dproj" -Depth 4', 'CHART path A.B -> C.D']) + CRLF);
    PutU(T + '\old.bom.txt', Plain(OLD_CMD), True);
    PutU(T + '\current.txt', Plain(NEW_CMD));
    PutU(T + '\legacy.txt', string.Join(CRLF, ['/// <remarks>', '/// Who writes this field (drag-lint report who-writes) for Unit1.TForm1.FCount,', '///   asked on 2026-10-06.',
      '///', '/// Totals: 1 write sites / 1 routines.', '/// </remarks>']) + CRLF);
    PutU(T + '\wrapped.txt', Doc(['/// COMMAND who-writes -Target "Unit1.TForm1.FCount"', '///   -Project "C:\P\App.dproj" -Depth 3']));
    PutU(T + '\mixed.txt', Plain('COMMAND who-writes -Target "Unit1.TForm1.FCount" --project "C:\P\App.dproj"'));
    PutU(T + '\unknown-arg.txt', Plain('COMMAND who-writes -Target "Unit1.TForm1.FCount" -Project "C:\P\App.dproj" -FooBar 3'));
    PutU(T + '\repeated.txt', Plain('COMMAND who-writes -Target "Unit1.TForm1.FCount" -Target "Unit1.TForm1.FOther" -Project "C:\P\App.dproj"'));
    PutU(T + '\notes.txt', 'Meeting notes' + CRLF + 'COMMAND who-writes -Target "X" -Project "P"' + CRLF);
    TFile.WriteAllBytes(T + '\latin1.txt', [$4E, $6F, $74, $65, $20, $E9, $FF, $0D, $0A]);  // dl:ok magic-literal@c32d -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
    PutU(T + '\picture.svg', '<svg/>');
    const LEFT = 'latin1.txt,legacy.txt,mixed.txt,notes.txt,picture.svg,repeated.txt,unknown-arg.txt,wrapped.txt';
    const MIGR = 'old.bom.txt,old.doc.txt,old.lf.txt,old.path.txt,old.plain.txt';
    var Before: TDictionary<string, string>:= Snap(T);
    try
      var R: TC4Res:= Fx.Run(['migrate-reports', T, '--dry-run', '--json']);
      FRec.Add('txt dry-run: exit 0', R.Code = 0, 'exit=' + IntToStr(R.Code));
      FRec.Add('txt dry-run: the migrated list', ListOf(R.J, 'migrated') = MIGR, 'got [' + ListOf(R.J, 'migrated') + ']');
      FRec.Add('txt dry-run: the left-alone list', ListOf(R.J, 'leftAlone') = LEFT, 'got [' + ListOf(R.J, 'leftAlone') + ']');
      var Ch: string:= Changed(T, Before);
      FRec.Add('txt dry-run: nothing is written', Ch = '', 'changed: ' + Ch);
    finally
      Before.Free;
    end;

    var Pre: TDictionary<string, string>:= Snap(T);
    var R2: TC4Res:= Fx.Run(['migrate-reports', T, '--json']);
    FRec.Add('txt: exit 0', R2.Code = 0, 'exit=' + IntToStr(R2.Code) + ' ' + R2.Out.Substring(0, Min(200, R2.Out.Length)));  // dl:ok large-magic-number@b5e6, magic-literal@b5e6 -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner; REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
    FRec.Add('txt: the migrated list', ListOf(R2.J, 'migrated') = MIGR, 'got [' + ListOf(R2.J, 'migrated') + ']');
    FRec.Add('txt: the current list', ListOf(R2.J, 'current') = 'current.txt', 'got [' + ListOf(R2.J, 'current') + ']');
    FRec.Add('txt: the left-alone list', ListOf(R2.J, 'leftAlone') = LEFT, 'got [' + ListOf(R2.J, 'leftAlone') + ']');
    FRec.Add('txt: nothing failed', ListOf(R2.J, 'failed') = '', 'got [' + ListOf(R2.J, 'failed') + ']');
    FRec.Add('txt: plain report out', HexOf(T + '\old.plain.txt') = HexOfText(Plain(NEW_CMD)), 'the plain report differs from the expected bytes');
    FRec.Add('txt: LF line ends are kept', HexOf(T + '\old.lf.txt') = HexOfText(Plain(NEW_CMD, #10)), 'the LF report differs from the expected bytes');
    FRec.Add('txt: the UTF-8 BOM is kept', HexOf(T + '\old.bom.txt') = HexOfText(Plain(NEW_CMD), True), 'the BOM report differs from the expected bytes');
    FRec.Add('txt: DocInsight report out', HexOf(T + '\old.doc.txt') = HexOfText(Doc(['/// ' + NEW_CMD])), 'the DocInsight report differs from the expected bytes');
    FRec.Add('txt: --to is written', TFile.ReadAllText(T + '\auto\old.path.txt').Contains('COMMAND path --target "A.B" --to "C.D" --project "C:\P\App.dproj" --depth 4' + CRLF), 'no --to in the path report');
    var Same: string:= '';
    for var Leaf: string in (LEFT + ',current.txt').Split([',']) do
    begin
      var H: string;
      if not Pre.TryGetValue(Leaf, H) or (H <> HexOf(T + '\' + Leaf)) then
        Same:= Same + Leaf + ' ';
    end;
    Pre.Free;
    FRec.Add('txt: every left-alone and current file is byte-identical', Same = '', 'changed: ' + Same);
    FRec.Add('txt reason: legacy header', C4Rx(Reason(R2.J, 'legacy.txt'), 'legacy header'), Reason(R2.J, 'legacy.txt'));
    FRec.Add('txt reason: wrapped line', C4Rx(Reason(R2.J, 'wrapped.txt'), 'wrapped'), Reason(R2.J, 'wrapped.txt'));
    FRec.Add('txt reason: mixed styles', C4Rx(Reason(R2.J, 'mixed.txt'), 'mixes'), Reason(R2.J, 'mixed.txt'));
    FRec.Add('txt reason: unknown argument', C4Rx(Reason(R2.J, 'unknown-arg.txt'), '-FooBar'), Reason(R2.J, 'unknown-arg.txt'));
    FRec.Add('txt reason: repeated argument', C4Rx(Reason(R2.J, 'repeated.txt'), 'without loss'), Reason(R2.J, 'repeated.txt'));
    FRec.Add('txt reason: not a report', C4Rx(Reason(R2.J, 'notes.txt'), 'not a drag-lint report'), Reason(R2.J, 'notes.txt'));
    FRec.Add('txt reason: not UTF-8', C4Rx(Reason(R2.J, 'latin1.txt'), 'not UTF-8'), Reason(R2.J, 'latin1.txt'));
    FRec.Add('txt reason: not a snapshot format', C4Rx(Reason(R2.J, 'picture.svg'), 'not a snapshot format'), Reason(R2.J, 'picture.svg'));

    var After: TDictionary<string, string>:= Snap(T);
    try
      var R3: TC4Res:= Fx.Run(['migrate-reports', T, '--json']);
      FRec.Add('txt second run: nothing left to migrate', ListOf(R3.J, 'migrated') = '', 'got [' + ListOf(R3.J, 'migrated') + ']');
      FRec.Add('txt second run: the migrated files are now current', ListOf(R3.J, 'current') = 'current.txt,' + MIGR, 'got [' + ListOf(R3.J, 'current') + ']');
      var Ch: string:= Changed(T, After);
      FRec.Add('txt second run: nothing is written', Ch = '', 'changed: ' + Ch);
    finally
      After.Free;
    end;

    var C: string:= Fx.P('csv');
    PutU(C + '\forms--App--20261010-1432.csv', '#,Form,Unit,How to open,Click,Control type,Handler,Opened by,Modal,Before you start,Other ways in,Confidence,Tester result,Notes' + CRLF +
      '1,"TfrmA","UnitA","Main menu","File > Open","TMenuItem","miOpenClick","TfrmMain","yes","","","high","",""' + CRLF);
    PutU(C + '\prices.csv', 'Item,Price' + CRLF + 'Nut,3' + CRLF);
    var CB: TDictionary<string, string>:= Snap(C);
    try
      var RC: TC4Res:= Fx.Run(['migrate-reports', C, '--json']);
      FRec.Add('csv: exit 0', RC.Code = 0, 'exit=' + IntToStr(RC.Code));
      FRec.Add('csv: nothing to migrate', ListOf(RC.J, 'migrated') = '', 'got [' + ListOf(RC.J, 'migrated') + ']');
      FRec.Add('csv: the forms CSV is current', ListOf(RC.J, 'current') = 'forms--App--20261010-1432.csv', 'got [' + ListOf(RC.J, 'current') + ']');
      FRec.Add('csv: the left-alone list', ListOf(RC.J, 'leftAlone') = 'prices.csv', 'got [' + ListOf(RC.J, 'leftAlone') + ']');
      FRec.Add('csv reason: not a forms CSV', C4Rx(Reason(RC.J, 'prices.csv'), 'not a forms CSV'), Reason(RC.J, 'prices.csv'));
      var Ch: string:= Changed(C, CB);
      FRec.Add('csv: old in = same bytes out', Ch = '', 'changed: ' + Ch);
    finally
      CB.Free;
    end;

    var G: string:= Fx.P('dot');
    PutU(G + '\who-calls--Unit1.TForm1.Go--20261010-1432.dot', 'digraph G {' + CRLF + '  n1 [label=<<TABLE><TR><TD>-Target</TD></TR></TABLE>>];' + CRLF + '  n1 -> n2;' + CRLF + '}' + CRLF);
    PutU(G + '\todo.dot', 'Graph of things to do' + CRLF);
    var GB: TDictionary<string, string>:= Snap(G);
    try
      var RG: TC4Res:= Fx.Run(['migrate-reports', G, '--json']);
      FRec.Add('dot: exit 0', RG.Code = 0, 'exit=' + IntToStr(RG.Code));
      FRec.Add('dot: nothing to migrate', ListOf(RG.J, 'migrated') = '', 'got [' + ListOf(RG.J, 'migrated') + ']');
      FRec.Add('dot: the chart DOT is current', ListOf(RG.J, 'current') = 'who-calls--Unit1.TForm1.Go--20261010-1432.dot', 'got [' + ListOf(RG.J, 'current') + ']');
      FRec.Add('dot: the left-alone list', ListOf(RG.J, 'leftAlone') = 'todo.dot', 'got [' + ListOf(RG.J, 'leftAlone') + ']');
      FRec.Add('dot reason: not a chart DOT', C4Rx(Reason(RG.J, 'todo.dot'), 'not a chart DOT'), Reason(RG.J, 'todo.dot'));
      var Ch: string:= Changed(G, GB);
      FRec.Add('dot: old in = same bytes out', Ch = '', 'changed: ' + Ch);
    finally
      GB.Free;
    end;

    PutU(Work + '\one\old.txt', Plain(OLD_CMD));
    var RT: TC4Res:= Fx.Run(['migrate-reports', Work + '\one\old.txt']);
    FRec.Add('text: a single file is migrated and both lines are shown', (RT.Code = 0) and C4Rx(RT.Out, '(?m)^migrated: .*old\.txt \(line 2\)') and RT.Out.Contains('  new: ' + NEW_CMD), RT.Out);
    FRec.Add('text: the summary line counts', C4Rx(RT.Out, 'migrate-reports: 1 file\(s\): 1 migrated, 0 already current, 0 left alone, 0 failed'), RT.Out);
    var RL: TC4Res:= Fx.Run(['migrate-reports', C]);
    FRec.Add('text: left-alone files are listed with the reason', C4Rx(RL.Out, '(?m)^left alone: .*prices\.csv -- not a forms CSV'), RL.Out);
    var RU: TC4Res:= Fx.Run(['migrate-reports']);
    FRec.Add('usage: no path exits 2', RU.Code = 2, 'exit=' + IntToStr(RU.Code));
    var RO: TC4Res:= Fx.Run(['migrate-reports', Work + '\one', '--frobnicate']);
    FRec.Add('usage: an unknown option exits 2', RO.Code = 2, 'exit=' + IntToStr(RO.Code));
    var RM: TC4Res:= Fx.Run(['migrate-reports', Work + '\no-such-folder', '--json']);
    FRec.Add('a missing path exits 1 and is listed as failed', (RM.Code = 1) and (ListOf(RM.J, 'failed') = 'no-such-folder'), 'exit=' + IntToStr(RM.Code) + ' failed=[' + ListOf(RM.J, 'failed') + ']');
    var RH: TC4Res:= Fx.Run(['migrate-reports', '--help']);
    FRec.Add('--help exits 0 and names the flags', (RH.Code = 0) and RH.Out.Contains('--dry-run') and RH.Out.Contains('--json') and RH.Out.Contains('--project'), 'exit=' + IntToStr(RH.Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1MigrateReportsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1MigrateReportsTest.G1MigrateReportsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1MigrateReportsCheck', ['txt dry-run: exit 0', 'txt dry-run: the migrated list', 'txt dry-run: the left-alone list', 'txt dry-run: nothing is written',
    'txt: exit 0', 'txt: the migrated list', 'txt: the current list', 'txt: the left-alone list', 'txt: nothing failed', 'txt: plain report out', 'txt: LF line ends are kept',
    'txt: the UTF-8 BOM is kept', 'txt: DocInsight report out', 'txt: --to is written', 'txt: every left-alone and current file is byte-identical',
    'txt reason: legacy header', 'txt reason: wrapped line', 'txt reason: mixed styles', 'txt reason: unknown argument', 'txt reason: repeated argument', 'txt reason: not a report',
    'txt reason: not UTF-8', 'txt reason: not a snapshot format', 'txt second run: nothing left to migrate', 'txt second run: the migrated files are now current',
    'txt second run: nothing is written', 'csv: exit 0', 'csv: nothing to migrate', 'csv: the forms CSV is current', 'csv: the left-alone list', 'csv reason: not a forms CSV',
    'csv: old in = same bytes out', 'dot: exit 0', 'dot: nothing to migrate', 'dot: the chart DOT is current', 'dot: the left-alone list', 'dot reason: not a chart DOT',
    'dot: old in = same bytes out', 'text: a single file is migrated and both lines are shown', 'text: the summary line counts', 'text: left-alone files are listed with the reason',
    'usage: no path exits 2', 'usage: an unknown option exits 2', 'a missing path exits 1 and is listed as failed', '--help exits 0 and names the flags']);
  TDUnitX.RegisterTestFixture(TDLT2g1MigrateReportsTest);

end.
