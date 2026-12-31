unit DLT.V250libnonunit25.NonUnitWalk;

/// <summary>2.5 lane LIBNONUNIT25: a folder / library walk counts a file that is not a Delphi compilation unit in
/// skipped-non-unit= (not parse-errors=) and stores no symbols from it.</summary>
/// <remarks>Five non-unit fixtures, one per group LIBPARSEERR25 found in the platform library: A1 a JvInterpreter
/// script sample (`unit a;` with no interface), A2 a headless script (`var .. begin .. end;`), B a package template
/// (`package %NAME%;`), C an .inc fragment parsed on its own (a typed constant with no const section; C2 the same with a UTF-8 BOM), D a JvExVCL
/// macro template (`WARNINGHEADER` after the unit header). Beside them a clean unit and a BROKEN unit (positive
/// control: a real unit with a syntax error still counts in parse-errors= and keeps its symbols). One `index &lt;dir&gt;`
/// run; RED on base 3ac2f3d6c: parse-errors=6, no skipped-non-unit field, symbols stored from the fixtures.
/// The classifier (DRagLint.Index.NonUnit.ClassifyNonUnit) is also asked white-box for the include edge cases.
/// Category v250libnonunit25.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>Raised by the fixture setup when the walk cannot be measured.</summary>
  ENonUnit25Setup = class(Exception);

  /// <summary>Non-unit classification on a folder walk.</summary>
  [TestFixture]
  [Category('v250libnonunit25')]
  TDLV250Libnonunit25NonUnitWalk = class
  strict private
    FWork      : string;
    FDb        : string;
    FSetupError: string;
    FIndexOut  : string;
    function Engine(const pArgs: array of string): TDLRunResult;
    function SymbolCount(const pFileName: string): Integer;
  public
    /// <summary>Writes the eight fixture files and indexes the folder once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The Done line counts the broken unit only in parse-errors= and the six fixtures in skipped-non-unit=.</summary>
    [Test] procedure DoneLineCounts;
    /// <summary>Each non-unit fixture prints one NONUNIT line naming its kind.</summary>
    /// <param name="pKind">The kind text the walk prints.</param>
    /// <param name="pCount">How many fixtures carry it.</param>
    [Test]
    [TestCase('unit-without-interface (A1, D)', 'unit-without-interface,2')]
    [TestCase('headless (A2)', 'headless,1')]
    [TestCase('template (B)', 'template,1')]
    [TestCase('inc-fragment (C, C2 with a BOM)', 'inc-fragment,2')]
    procedure NonUnitLines(const pKind: string; pCount: Integer);
    /// <summary>A non-unit keeps its files row and no symbols; a clean and a broken unit keep theirs.</summary>
    /// <param name="pFile">The fixture file name.</param>
    /// <param name="pHasSymbols">'yes' = at least one symbol row; 'no' = none.</param>
    [Test]
    [TestCase('A1 sample', 'nu_sample.pas,no')]
    [TestCase('A2 headless', 'nu_headless.pas,no')]
    [TestCase('B template', 'template.dpk,no')]
    [TestCase('C inc fragment', 'NuErrors.inc,no')]
    [TestCase('C2 inc fragment with a UTF-8 BOM', 'NuBomErrors.inc,no')]
    [TestCase('D JvExVCL template', 'JvExNuFoo.pas,no')]
    [TestCase('control clean unit', 'NuGood.pas,yes')]
    [TestCase('control broken unit', 'NuBad.pas,yes')]
    procedure SymbolsStored(const pFile, pHasSymbols: string);
    /// <summary>The non-units keep their files row (an incremental run skips them as up to date).</summary>
    [Test] procedure FilesRowsKept;
    /// <summary>White-box: ClassifyNonUnit on one text.</summary>
    /// <param name="pName">The file name (its extension matters).</param>
    /// <param name="pText">The text; | stands for a line break.</param>
    /// <param name="pKind">The expected kind text ('-' = a unit).</param>
    [Test]
    [TestCase('unit without interface', 'a.pas~unit a;|procedure main;|begin|end;~unit-without-interface', '~')]
    [TestCase('include before section word declines', 'x.pas~unit X;|{$I hdr.inc}|uses A;~-', '~')]
    [TestCase('include then macro word', 'x.pas~unit X;|{$I jvcl.inc}|WARNINGHEADER|interface~unit-without-interface', '~')]
    [TestCase('IO-check switch is not an include', 'x.pas~unit X;{$I+}|interface|end.~-', '~')]
    [TestCase('template package', 't.dpk~package %NAME%;~template', '~')]
    [TestCase('headless pas', 's.pas~var A: Integer;|begin|end;~headless', '~')]
    [TestCase('headless dpr is a program', 's.dpr~var A: Integer;|begin|end.~-', '~')]
    [TestCase('include before headless declines', 's.pas~{$I defs.inc}|var A: Integer;~-', '~')]
    [TestCase('commented unit with interface', 'g.pas~// c|unit Good; { x }|(* y *)|interface~-', '~')]
    [TestCase('inc', 'e.inc~X = 10;~inc-fragment', '~')]
    [TestCase('inc with a BOM left in the text', 'e.inc~'#$FEFF'X = 10;~inc-fragment', '~')]
    [TestCase('inc typed constant item', 'e.inc~  A: array[0..1] of string = (|''a'', ''b'');~inc-fragment', '~')]
    [TestCase('inc string literal', 'e.inc~''7.17.0.0''~inc-fragment', '~')]
    [TestCase('inc markup', 'e.inc~<?xml version="1.0" ?>~inc-fragment', '~')]
    [TestCase('inc statement fragment', 'e.inc~if (A < 1) and~inc-fragment', '~')]
    [TestCase('inc broken code with a section keyword stays an error (M4)', 'e.inc~type TBroken = record X: ;~-', '~')]
    [TestCase('inc uses-list shape is left to the uses-fragment rule', 'e.inc~SysUtils;~-', '~')]
    [TestCase('inc routine', 'e.inc~procedure P;|begin|  if then|end;~-', '~')]
    procedure ClassifyText(const pName, pText, pKind: string);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DRagLint.Index.NonUnit;

const
  MSG_LEN = 1500;
  TEXT_A1 = 'unit a;'#10#10'procedure NuSampleMain;'#10'var'#10'  NuDlg: TForm;'#10'begin'#10 +
    '  NuDlg := TForm.Create(nil);'#10'  NuDlg.ShowModal;'#10'end;'#10#10'end.'#10;
  TEXT_A2 = 'var'#10'  NuHeadA: array[1..10] of integer;'#10'begin'#10'  Result := NuHeadA[10];'#10'end;'#10;
  TEXT_B = 'package %NAME%;'#10#10'{$R *.res}'#10#10'requires'#10'  rtl;'#10#10'contains'#10 +
    '  %UNITS%;'#10#10'end.'#10;
  TEXT_C = '  NuErrorMessages: array[0..1] of string = ('#10'    ''first'','#10'    ''second'');'#10;
  TEXT_D = 'unit JvExNuFoo;'#10#10'{$I jvcl.inc}'#10'{MACROINCLUDE JvExControls.macros}'#10#10'WARNINGHEADER'#10#10 +
    'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  CONTROL_DECL_DEFAULT(SpeedButton)'#10#10 +
    'implementation'#10#10'CONTROL_IMPL_DEFAULT(SpeedButton)'#10#10'end.'#10;
  TEXT_GOOD = 'unit NuGood;'#10'interface'#10'type'#10'  TNuGood = class'#10'  public'#10'    procedure Work;'#10 +
    '  end;'#10'implementation'#10'procedure TNuGood.Work;'#10'begin'#10'end;'#10'end.'#10;
  TEXT_BAD = 'unit NuBad;'#10'interface'#10'type'#10'  TNuBad = class'#10'  public'#10'    procedure Work(;'#10 +
    '  end;'#10'implementation'#10'procedure TNuBad.Work;'#10'begin'#10'  if then ) end end;'#10'end.'#10;

function TDLV250Libnonunit25NonUnitWalk.Engine(const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, FWork);
end;

{ The symbol rows of the one file named pFileName; -1 when the file has no files row. }
function TDLV250Libnonunit25NonUnitWalk.SymbolCount(const pFileName: string): Integer;
begin
  var Sql: string:= Format('SELECT ''NUFILE='' || COUNT(*) FROM files WHERE path LIKE ''%%\%s'' UNION ALL SELECT ''NUSYM='' || COUNT(s.id) FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%%\%s''', [pFileName, pFileName]);  // dl:ok sql-like-leading-wildcard@0400 -- REVIEWED 2026-12-23 v250 LIBNONUNIT25: a seven-file fixture DB; the path suffix match is the point
  var Out: string:= Engine(['sql', '--db', FDb, '--query', Sql]).StdOut;
  var MF: TMatch:= TRegEx.Match(Out, 'NUFILE=(\d+)');
  var MS: TMatch:= TRegEx.Match(Out, 'NUSYM=(\d+)');
  if not (MF.Success and MS.Success) then
    raise ENonUnit25Setup.Create('sql gave no counts: ' + Copy(Out, 1, MSG_LEN));
  Result:= if StrToInt(MF.Groups[1].Value) = 0 then -1 else StrToInt(MS.Groups[1].Value);
end;

procedure TDLV250Libnonunit25NonUnitWalk.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v250libnonunit25');
  try
    var Src: string:= TPath.Combine(FWork, 'src');
    TDirectory.CreateDirectory(Src);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'nu_sample.pas'), TEXT_A1);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'nu_headless.pas'), TEXT_A2);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'template.dpk'), TEXT_B);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'NuErrors.inc'), TEXT_C);
    { C2: the same fragment with a UTF-8 BOM (fibplus Locales\*.inc); ANSI-decoded, the BOM hid the first word }
    TFile.WriteAllBytes(TPath.Combine(Src, 'NuBomErrors.inc'), TEncoding.UTF8.GetPreamble + TEncoding.ASCII.GetBytes(TEXT_C.Replace(#10, #13#10)));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'JvExNuFoo.pas'), TEXT_D);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'NuGood.pas'), TEXT_GOOD);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'NuBad.pas'), TEXT_BAD);
    FDb:= TPath.Combine(FWork, 'nonunit.sqlite');
    var Run: TDLRunResult:= Engine(['index', Src, '--db', FDb]);
    FIndexOut:= Run.StdOut + Run.StdErr;
    if not TFile.Exists(FDb) then
      raise ENonUnit25Setup.Create('index made no db: ' + Copy(FIndexOut, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-23 v250 LIBNONUNIT25: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV250Libnonunit25NonUnitWalk.TearDownFixture;
begin
  if not FWork.IsEmpty then
    TDLWorkDir.Drop(FWork);
end;

procedure TDLV250Libnonunit25NonUnitWalk.DoneLineCounts;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(TRegEx.IsMatch(FIndexOut, 'parse-errors=1, skipped-non-unit=6, include-parts=2, no-symbols=2\s*$', [roMultiLine]),
    'Done line: ' + Copy(FIndexOut, 1, MSG_LEN));
end;

procedure TDLV250Libnonunit25NonUnitWalk.NonUnitLines(const pKind: string; pCount: Integer);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(pCount, TRegEx.Matches(FIndexOut, 'NONUNIT: ' + TRegEx.Escape(pKind) + ':').Count,
    pKind + ': ' + Copy(FIndexOut, 1, MSG_LEN));
end;

procedure TDLV250Libnonunit25NonUnitWalk.SymbolsStored(const pFile, pHasSymbols: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var N: Integer:= SymbolCount(pFile);
  Assert.IsTrue(N >= 0, pFile + ' has no files row');
  Assert.AreEqual(SameText(pHasSymbols, 'yes'), N > 0, pFile + ': ' + IntToStr(N) + ' symbol rows');
end;

procedure TDLV250Libnonunit25NonUnitWalk.FilesRowsKept;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Again: TDLRunResult:= Engine(['index', TPath.Combine(FWork, 'src'), '--db', FDb]);
  var Txt: string:= Again.StdOut + Again.StdErr;
  Assert.IsTrue(TRegEx.IsMatch(Txt, 'skipped 8 up-to-date'), 'second run: ' + Copy(Txt, 1, MSG_LEN));
end;

procedure TDLV250Libnonunit25NonUnitWalk.ClassifyText(const pName, pText, pKind: string);
begin
  Assert.AreEqual(if pKind = '-' then '' else pKind, NonUnitKindText(ClassifyNonUnit(pName, pText.Replace('|', #13#10))), pName + ': ' + pText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250Libnonunit25NonUnitWalk);

end.
