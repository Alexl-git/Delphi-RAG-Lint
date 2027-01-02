unit DLT.V320trans.FireMonkey;

/// <summary>2.20 TRANS320: the texts of FireMonkey forms are in the table of export-texts.</summary>
/// <remarks>Spec: docs\wiki\export-texts.md. Category v320trans.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>.fmx files.</summary>
  [TestFixture]
  [Category('v320trans')]
  TDLV320FireMonkeyTest = class
  strict private
    FWork: string;
    function P(const pName: string): string;
    function Rows(const pAsked: TArray<string>): string;
  public
    /// <summary>A project with a form, its version for a phone and a form that inherits from it.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Texts of the forms of a project and of a folder; style, font and the name of a component are marked.</summary>
    [Test] procedure Texts;
    /// <summary>A form file without a unit of its name is not read.</summary>
    [Test] procedure OnlyOfUnits;
  end;

implementation

uses
  System.IOUtils, System.SysUtils, DLT.Engine, DLT.WorkDir;

function TDLV320FireMonkeyTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV320FireMonkeyTest.Setup;
begin
  FWork:= TDLWorkDir.New('v320fmx');
  TDLWorkDir.WriteAsciiCrlf(P('App.dpr'), 'program App;'#10'uses'#10'  uMain in ''uMain.pas'' {Main},'#10'  uChild in ''uChild.pas'' {Child};'#10'begin'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uMain.pas'), 'unit uMain;'#10'interface'#10'uses'#10'  FMX.Forms, FMX.StdCtrls;'#10'type'#10'  TMain = class(TForm)'#10'    lblHead: TLabel;'#10 +
    '  end;'#10'implementation'#10'{$R *.fmx}'#10'{$R *.iPhone.fmx IOS}'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uChild.pas'), 'unit uChild;'#10'interface'#10'uses'#10'  uMain;'#10'type'#10'  TChild = class(TMain)'#10'  end;'#10'implementation'#10'{$R *.fmx}'#10 +
    'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uMain.fmx'), 'object Main: TMain'#10'  Caption = ''Main form'''#10'  DesignerMasterStyle = 0'#10'  object lblHead: TLabel'#10 +
    '    StyledSettings = [Size]'#10'    Size.Width = 120.000000000000000000'#10'    StyleLookup = ''listheader style'''#10'    TextSettings.Font.Family = ''Comic Sans MS'''#10 +
    '    Text = ''Orders of today'''#10'  end'#10'  object Label2: TLabel'#10'    Text = ''Label2'''#10'  end'#10 +
    '  object Links: TLinks'#10'    Columns = <'#10'      item'#10'        MemberName = ''Order place'''#10'        Header = ''Place'''#10'      end>'#10'  end'#10'end'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uMain.iPhone.fmx'), 'inherited Main_iPhone: TMain_iPhone'#10'  inherited lblHead: TLabel'#10'    Text = ''Orders'''#10'  end'#10'end'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uChild.fmx'), 'inherited Child: TChild'#10'  Caption = ''Child form'''#10'end'#10);
  TDLWorkDir.WriteAsciiCrlf(P('Other.fmx'), 'object Other: TOther'#10'  Caption = ''Left over'''#10'end'#10);
end;

procedure TDLV320FireMonkeyTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `key=text (reason);` }
function TDLV320FireMonkeyTest.Rows(const pAsked: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['export-texts', '--output', P('texts.csv')];
  var Answer: TDLRunResult:= TDLEngine.Run(Arguments + pAsked, FWork);
  Assert.AreEqual(0, Answer.ExitCode, Answer.StdErr);
  Result:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(P('texts.csv'));
  for var I: Integer:= 1 to High(Lines) do
  begin
    var Cells: TArray<string>:= Lines[I].Split([',']);
    Result:= Result + Cells[0].Substring(Cells[0].IndexOf(':') + 1) + '=' + Cells[2] + (if Cells[3] = '' then '' else ' (' + Cells[3] + ')') + ';';
  end;
end;

procedure TDLV320FireMonkeyTest.Texts;
const
  EXPECTED: array[0..8] of string = ('uMain/(form)/Caption=Main form;', 'uMain/lblHead/StyleLookup=listheader style (setting);',
    'uMain/lblHead/TextSettings.Font.Family=Comic Sans MS (font);', 'uMain/lblHead/Text=Orders of today;', 'uMain/Label2/Text=Label2 (name of the component);',
    '=Order place (name in the database);', '=Place;', 'uMain.iPhone/lblHead/Text=Orders;', 'uChild/(form)/Caption=Child form;');
begin
  for var Asked: string in ['--project=App.dpr', '--root=.'] do
  begin
    var Found: string:= Rows([Asked.Split(['='])[0], TPath.GetFullPath(P(Asked.Split(['='])[1]))]);
    for var One: string in EXPECTED do
      Assert.Contains(Found, One, Asked);
  end;
end;

procedure TDLV320FireMonkeyTest.OnlyOfUnits;
begin
  Assert.DoesNotContain(Rows(['--root', FWork]), 'Left over');
  TDLWorkDir.WriteAsciiCrlf(P('Other.pas'), 'unit Other;'#10'interface'#10'implementation'#10'end.'#10);
  Assert.Contains(Rows(['--root', FWork]), 'Left over', 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320FireMonkeyTest);
end.
