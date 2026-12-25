unit DLT.V280silent28.Rules;

/// <summary>2.8: rules that were silent on the obvious wrong code (found while the examples of all rules were written):
/// unbalanced-begin-end with one missing "end", format-specifier-type-mismatch with a typed parameter and with a literal
/// number, dfm-property-not-declared below a library class, and lint-all --project for a program without units.</summary>
/// <remarks>Each rule has a wrong text that it must report on one line, and a right text that it must not report.
/// Category v280silent28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>Lints small sources written by the test.</summary>
  [TestFixture]
  [Category('v280silent28')]
  TDLTV280SilentTest = class
  strict private
    FWork: string;
    procedure Put(const pName, pText: string);
    function Run(const pArgs: TArray<string>): TDLFindings;
    class function LinesOf(const pFound: TDLFindings; const pRule: string): string; static;
    function LintedLines(const pName, pText, pRule: string): string;
  public
    /// <summary>Makes the work folder and an empty lint configuration.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>One missing "end": the finding stands on the "begin" of the routine that is not closed.</summary>
    /// <param name="pText">The source, ~ for a line break.</param>
    /// <param name="pLines">Expected lines.</param>
    [Test]
    [TestCase('NestedBlock', 'unit U;~interface~implementation~procedure P;~begin~  if Now > 1 then~  begin~    Beep;~end;~end.|5', '|')]
    [TestCase('FirstOfTwo', 'unit U;~interface~implementation~procedure P;~begin~  while True do begin~    Beep;~end;~procedure Q;~begin~  Beep;~end;~end.|5', '|')]
    [TestCase('Try', 'unit U;~interface~implementation~procedure P;~begin~  try~    Beep;~  finally~    Beep;~end;~end.|5', '|')]
    [TestCase('Case', 'unit U;~interface~implementation~procedure P(A: Integer);~begin~  case A of~    1: Beep;~end;~end.|5', '|')]
    [TestCase('Program', 'program U;~procedure P;~begin~  if Now > 1 then~  begin~    Beep;~end;~begin~  P;~end.|3', '|')]
    procedure MissingEndIsReported(const pText, pLines: string);
    /// <summary>Correct code with every construct that ends with "end" is not reported; a unit with the old "begin" section too.</summary>
    [Test] procedure BalancedCodeIsSilent;
    /// <summary>The declared type of a parameter or local, and a literal number, are compared with the format specifier.</summary>
    [Test] procedure FormatArgumentTypes;
    /// <summary>A component class of the project whose ancestor only the library index has.</summary>
    [Test] procedure DfmPropertyBelowLibraryClass;
    /// <summary>lint-all --project lints a program without units.</summary>
    [Test] procedure ProgramWithoutUnits;
    /// <summary>Control: a program that names a unit file that does not exist is still refused.</summary>
    [Test] procedure ProgramWithLostUnitIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

// positive-control: unbalanced-begin-end
// positive-control: format-specifier-type-mismatch
// positive-control: dfm-property-not-declared
const
  RULE_BALANCE = 'unbalanced-begin-end';
  RULE_FORMAT = 'format-specifier-type-mismatch';
  RULE_DFM = 'dfm-property-not-declared';
  RULE_TRUE = 'boolean-comparison-true';
  BALANCED = 'unit U;~interface~uses System.SysUtils;~type~  TKind = record~    case Integer of~      0: (A: Integer);~  end;~  TThing = class~'
    + '    procedure &End;~  end;~implementation~procedure TThing.&End;~begin~end;~procedure P(A: Integer);~  procedure Q;~  begin~    try~'
    + '      case A of~        1: begin Beep; end;~      else~        Beep;~      end;~    except~      on E: Exception do begin raise; end;~'
    + '    end;~  end;~var~  X: TProc;~begin~  X := procedure begin Q; end;~  X();~  TThing.Create.&End;~end;~'
    + 'function Z: Integer;~asm~  mov eax, 1~@end:~end;~begin~  P(1);~end.';
  FORMATS = 'unit U;~interface~implementation~uses System.SysUtils;~procedure P(ACount: Integer; const AName: string; AAny: TObject);~var~  Part: Double;~begin~'
    + '  Part := 1;~'
    + '  Writeln(Format(''%s'', [ACount]));~'   { 10 }
    + '  Writeln(Format(''%d'', [Part]));~'     { 11 }
    + '  Writeln(Format(''%s'', [5]));~'        { 12 }
    + '  Writeln(Format(''%f'', [5]));~'        { 13 }
    + '  Writeln(Format(''%d'', [AName]));~'    { 14 }
    + '  Writeln(Format(''%d %s %f %f %x'', [ACount, AName, Part, 1.5, $FF]));~'
    + '  Writeln(Format(''%s'', [AAny]));~end;~end.';

procedure TDLTV280SilentTest.Setup;
begin
  FWork:= TDLWorkDir.New('v280silent28');
  Put('empty.json', '{}');
end;

procedure TDLTV280SilentTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV280SilentTest.Put(const pName, pText: string);
begin
  var Path: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Path));
  TFile.WriteAllText(Path, pText.Replace('~', #13#10), TEncoding.ASCII);
end;

function TDLTV280SilentTest.Run(const pArgs: TArray<string>): TDLFindings;
begin
  Result:= TDLJson.Findings(TDLEngine.Run(pArgs + ['--json', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir',
    TDLPaths.Repo('rules')], FWork).StdOut);
end;

class function TDLTV280SilentTest.LinesOf(const pFound: TDLFindings; const pRule: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var Item: TDLFinding in pFound.Items do
    if Item.Rule = pRule then Lines:= Lines + [Item.StartLine.ToString];
  Result:= string.Join(' ', Lines);
end;

function TDLTV280SilentTest.LintedLines(const pName, pText, pRule: string): string;
begin
  Put(pName, pText);
  var Found: TDLFindings:= Run(['lint', TPath.Combine(FWork, pName), '--library-db', 'none']);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  Result:= LinesOf(Found, pRule);
end;

procedure TDLTV280SilentTest.MissingEndIsReported(const pText, pLines: string);
begin
  Assert.AreEqual(pLines, LintedLines('U.pas', pText, RULE_BALANCE));
end;

procedure TDLTV280SilentTest.BalancedCodeIsSilent;
begin
  Assert.AreEqual('', LintedLines('U.pas', BALANCED, RULE_BALANCE));
end;

procedure TDLTV280SilentTest.FormatArgumentTypes;
begin
  Assert.AreEqual('10 11 12 13 14', LintedLines('U.pas', FORMATS, RULE_FORMAT));
end;

procedure TDLTV280SilentTest.DfmPropertyBelowLibraryClass;
begin
  var LibDb: string:= TPath.Combine(FWork, 'library.sqlite');
  var Db: string:= TPath.Combine(FWork, 'own.sqlite');
  Put('own\Gauges.pas', 'unit Gauges;~interface~uses System.Classes;~type~  TGauge = class(TComponent)~  private~    FLevel: Integer;~  published~'
    + '    property Level: Integer read FLevel write FLevel;~  end;~implementation~end.~');
  Put('own\Main.pas', 'unit Main;~interface~uses System.Classes, Vcl.Forms, Gauges;~type~  TMainForm = class(TForm)~    Gauge: TGauge;~  end;~'
    + 'implementation~{$R *.dfm}~end.~');
  Put('own\Main.dfm', 'object MainForm: TMainForm~  object Gauge: TGauge~    Level = 3~    Colour = 4~  end~end~');
  TDLEngine.Run(['index', TDLPaths.Repo('tests\fixtures\v280examples28\library'), '--db', LibDb], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'own'), '--db', Db], FWork);
  Assert.AreEqual('4', LinesOf(Run(['lint-all', '--db', Db, '--library-db', LibDb, '--enable', RULE_DFM]), RULE_DFM), 'with the library');
  Assert.AreEqual('', LinesOf(Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', RULE_DFM]), RULE_DFM), 'chain unknown: silent');
end;

procedure TDLTV280SilentTest.ProgramWithoutUnits;
begin
  Put('Alone.dpr', 'program Alone;~var~  Done: Boolean;~begin~  Done := False;~  if Done = True then~    Writeln(1);~end.~');
  var Main: string:= TPath.Combine(FWork, 'Alone.dpr');
  var Db: string:= TPath.Combine(FWork, 'alone.sqlite');
  TDLEngine.Run(['index', '--project', Main, '--db', Db], FWork);
  Assert.AreEqual('6', LinesOf(Run(['lint-all', '--db', Db, '--library-db', 'none']), RULE_TRUE), 'control: without --project');
  Assert.AreEqual('6', LinesOf(Run(['lint-all', '--db', Db, '--library-db', 'none', '--project', Main]), RULE_TRUE));
end;

procedure TDLTV280SilentTest.ProgramWithLostUnitIsRefused;
const
  EXIT_USAGE = 2;
begin
  Put('Lost.dpr', 'program Lost;~uses~  Gone in ''Gone.pas'';~begin~end.~');
  var Main: string:= TPath.Combine(FWork, 'Lost.dpr');
  var Db: string:= TPath.Combine(FWork, 'lost.sqlite');
  TDLEngine.Run(['index', '--project', Main, '--db', Db], FWork);
  Assert.AreEqual(EXIT_USAGE, Integer(TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--project', Main], FWork).ExitCode));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280SilentTest);

end.
