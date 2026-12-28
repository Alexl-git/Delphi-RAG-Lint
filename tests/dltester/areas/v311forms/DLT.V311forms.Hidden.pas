unit DLT.V311forms.Hidden;

/// <summary>A type, routine or constant in the implementation section of a used unit is not the one a file means.</summary>
/// <remarks>Uses the cases of v290byname29: there a stranger stands in a unit nobody uses, here Main uses that unit and the stranger's declarations
/// stand in its implementation section. The number of findings has to be the same. Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Lints one case at a time.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311HiddenTest = class
  strict private
    FWork: TC4Fx;
  public
    /// <summary>Indexes the library units.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The finding the first line of Main.pas names is there, once for each time it says.</summary>
    /// <param name="pCase">A folder of tests\dltester\areas\v290byname29\fixture.</param>
    [TestCase('BareScopedValue', 'bare-scoped-value')]
    [TestCase('LeakOfClass', 'leak-of-class')]
    [TestCase('LeakOfNothingHeld', 'leak-of-nothing-held')]
    [TestCase('LeakOfThread', 'leak-of-thread')]
    [TestCase('LimitInLoop', 'limit-in-loop')]
    [TestCase('MethodHiddenByHelper', 'method-hidden-by-helper')]
    [TestCase('ParamNeverWritten', 'param-never-written')]
    [TestCase('RecordMethod', 'record-method')]
    [TestCase('RegisteredClass', 'registered-class')]
    [TestCase('UnassignedProved', 'unassigned-proved')]
    [TestCase('WriteThroughClass', 'write-through-class')]
    [TestCase('DefaultOfOverride', 'default-of-override')]
    [TestCase('ParameterOfInterface', 'parameter-of-interface')]
    procedure AHiddenNamesakeChangesNothing(const pCase: string);
    /// <summary>A form file: the class with the property stands in the interface of a used unit; another of its name, without it, in the
    /// implementation section of a second one.</summary>
    [Test] procedure TheClassOfAFormFile;
    /// <summary>'TPanel' in a comparison is that of the VCL when the project has another TPanel only in a unit the file does not use: no fix.
    /// Once the file uses that unit, the fix is written.</summary>
    [Test] procedure ClassNameOfALibraryClass;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths;

const
  AREA = 'v311hidden';
  CASES = 'tests\dltester\areas\v290byname29\fixture\';
  LIBRARY_UNITS = 'tests\fixtures\v280examples28\library';
  LIBRARY_DB = 'lib\library.sqlite';
  CRLF = #13#10;

procedure TDLTV311HiddenTest.SetupFixture;
begin
  FWork:= TC4Fx.Create(AREA);
  FWork.CopyFixture(LIBRARY_UNITS, 'library');
  ForceDirectories(FWork.P('lib'));
  FWork.Run(['index', FWork.P('library'), '--db', FWork.P(LIBRARY_DB), '--library-db', 'none']);
end;

procedure TDLTV311HiddenTest.TearDownFixture;
begin
  FWork.Free;
end;

{ The unit with all it declares moved from its interface into its implementation section. }
function Hidden(const pSource: string): string;
begin
  var Parts: TMatch:= TRegEx.Match(pSource, '^(.*?)^interface\b(.*?)^implementation\b(.*)$', [roSingleLine, roMultiLine, roIgnoreCase]);
  Assert.IsTrue(Parts.Success, pSource);
  var Declared: string:= TRegEx.Replace(Parts.Groups[2].Value, '(?m)^((?:procedure|function)\b[^\r\n]*;)', '$1 forward;');
  Result:= Parts.Groups[1].Value + 'interface' + CRLF + CRLF + 'implementation' + Declared + pSource.Substring(Parts.Groups[3].Index - 1);
end;

{ Main with one more unit at the end of its first uses clause: the last one wins. }
function UsesToo(const pMain, pUnit: string): string;
begin
  var Clause: TMatch:= TRegEx.Match(pMain, '^uses\b[^;]*', [roMultiLine, roIgnoreCase]);
  if Clause.Success and (Clause.Index < pMain.IndexOf('implementation')) then
    Exit(pMain.Insert(Clause.Index - 1 + Clause.Length, ', ' + pUnit));
  Result:= TRegEx.Replace(pMain, '^interface\b', 'interface uses ' + pUnit + ';', [roMultiLine]);
end;

procedure TDLTV311HiddenTest.AHiddenNamesakeChangesNothing(const pCase: string);
begin
  FWork.CopyFixture(CASES + pCase + '\app', pCase);
  FWork.CopyFixture(CASES + pCase + '\stranger', pCase);
  var Main: string:= TFile.ReadAllText(FWork.P(pCase + '\Main.pas'));
  for var Path: string in TDirectory.GetFiles(TDLPaths.Repo(CASES + pCase + '\stranger')) do
  begin
    var Copied: string:= FWork.P(pCase + '\' + ExtractFileName(Path));
    TFile.WriteAllText(Copied, Hidden(TFile.ReadAllText(Path)));
    Main:= UsesToo(Main, ChangeFileExt(ExtractFileName(Path), ''));
  end;
  TFile.WriteAllText(FWork.P(pCase + '\Main.pas'), Main);
  var Head: TMatch:= TRegEx.Match(Main, '^// ([\w-]+): (\d+)');
  Assert.IsTrue(Head.Success, 'the first line does not say "// rule: number"');
  FWork.Run(['index', FWork.P(pCase), '--db', FWork.P(pCase + '.sqlite'), '--library-db', FWork.P(LIBRARY_DB)]);
  var Said: string:= FWork.Run(['lint-all', '--db', FWork.P(pCase + '.sqlite'), '--library-db', FWork.P(LIBRARY_DB), '--rule', Head.Groups[1].Value, '--json']).Out;
  Assert.AreEqual(StrToInt(Head.Groups[2].Value), TRegEx.Matches(Said, '"rule(?:_id)?"\s*:\s*"' + TRegEx.Escape(Head.Groups[1].Value) + '"').Count, Said);
end;

procedure TDLTV311HiddenTest.TheClassOfAFormFile;
const
  RULE = 'dfm-property-not-declared';
  PARTS = 'unit Parts;' + CRLF + 'interface' + CRLF + 'uses System.Classes;' + CRLF + 'type' + CRLF + '  TGauge = class(TComponent)' + CRLF +
    '  published' + CRLF + '    property Tempo: Integer read FTempo write FTempo;' + CRLF + '  end;' + CRLF + 'implementation' + CRLF + 'end.' + CRLF;
  OTHER = 'unit Other;' + CRLF + 'interface' + CRLF + 'uses System.Classes;' + CRLF + 'implementation' + CRLF + 'type' + CRLF +
    '  TGauge = class(TComponent)' + CRLF + '  published' + CRLF + '    property Pace: Integer read FPace write FPace;' + CRLF + '  end;' + CRLF + 'end.' + CRLF;
  MAIN = 'unit Main;' + CRLF + 'interface' + CRLF + 'uses System.Classes, Vcl.Forms, Parts, Other;' + CRLF + 'type' + CRLF + '  TMainForm = class(TForm)' + CRLF +
    '    Gauge: TGauge;' + CRLF + '  end;' + CRLF + 'implementation' + CRLF + '{$R *.dfm}' + CRLF + 'end.' + CRLF;
  FORM = 'object MainForm: TMainForm' + CRLF + '  object Gauge: TGauge' + CRLF + '    Tempo = 3' + CRLF + '    Pace = 4' + CRLF + '  end' + CRLF + 'end' + CRLF;
begin
  ForceDirectories(FWork.P('form'));
  TFile.WriteAllText(FWork.P('form\Parts.pas'), PARTS);
  TFile.WriteAllText(FWork.P('form\Other.pas'), OTHER);
  TFile.WriteAllText(FWork.P('form\Main.pas'), MAIN);
  TFile.WriteAllText(FWork.P('form\Main.dfm'), FORM);
  FWork.Run(['index', FWork.P('form'), '--db', FWork.P('form.sqlite'), '--library-db', FWork.P(LIBRARY_DB)]);
  var Said: string:= FWork.Run(['lint-all', '--db', FWork.P('form.sqlite'), '--library-db', FWork.P(LIBRARY_DB), '--rule', RULE, '--json']).Out;
  Assert.IsTrue(Said.Contains('Pace'), 'Pace is a property of the hidden class only: ' + Said);
  Assert.IsFalse(Said.Contains('Tempo'), Said);
end;

procedure TDLTV311HiddenTest.ClassNameOfALibraryClass;
const
  RULE = 'classname-string-compare';
  WIDGETS = 'unit Widgets;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TPanel = class' + CRLF + '    Depth: Integer;' + CRLF + '  end;' + CRLF +
    'implementation' + CRLF + 'end.' + CRLF;
  MAIN = 'unit Main;' + CRLF + 'interface' + CRLF + 'uses System.Classes%s;' + CRLF + 'function IsPanel(pSender: TComponent): Boolean;' + CRLF + 'implementation' + CRLF +
    'function IsPanel(pSender: TComponent): Boolean;' + CRLF + 'begin' + CRLF + '  Result:= pSender.ClassName = ''TPanel'';' + CRLF + 'end;' + CRLF + 'end.' + CRLF;

  function Fixed(const pName, pUses: string): Boolean;
  begin
    ForceDirectories(FWork.P(pName));
    var Path: string:= FWork.P(pName + '\Main.pas');
    TFile.WriteAllText(FWork.P(pName + '\Widgets.pas'), WIDGETS);
    { a class of the project that descends from TComponent: the fix asks for the type of pSender in the project }
    TFile.WriteAllText(FWork.P(pName + '\Base.pas'), 'unit Base;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TBase = class' + CRLF + '  end;' + CRLF + 'implementation' + CRLF + 'end.' + CRLF);
    TFile.WriteAllText(Path, Format(MAIN, [', Base' + pUses]).Replace('TComponent', 'TBase'));
    FWork.Run(['index', FWork.P(pName), '--db', FWork.P(pName + '.sqlite'), '--library-db', FWork.P(LIBRARY_DB)]);
    FWork.Run(['lint', Path, '--db', FWork.P(pName + '.sqlite'), '--library-db', FWork.P(LIBRARY_DB), '--rule', RULE, '--fix', '--fix-rule', RULE, '--apply', '--no-compile-gate']);
    Result:= TFile.ReadAllText(Path).Contains('ClassType = TPanel');
  end;

begin
  Assert.IsTrue(Fixed('seen', ', Widgets'), 'the file uses the unit: the fix is due');
  Assert.IsFalse(Fixed('unseen', ''), 'the text can mean the panel of the library');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311HiddenTest);

end.
