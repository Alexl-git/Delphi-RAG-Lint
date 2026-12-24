unit DLT.V260xfp262.AnyCaseScope;

/// <summary>XFP26-2: unit-missing-from-uses judged a name by the declarations spelled in ITS letter case whenever one
/// existed, so `DWord` in a file that uses the unit declaring `DWORD` was reported as missing the unrelated unit that
/// spells it `DWord`. A declaration of the name in any letter case in a used unit puts it in scope; a name no used unit
/// declares is still reported, and every unit declaring it -- in any case -- is a candidate.</summary>
/// <remarks>The declaring units live in a library index the project index was built without, so the refs are unbound:
/// that is the state the false reports came from.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The letter-case checks of unit-missing-from-uses over a project index and a library index.</summary>
  [TestFixture]
  [Category('v260xfp262')]
  TDLTV260AnyCaseScopeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260AnyCaseScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'unit-missing-from-uses';

{ the lines of pText that report the rule in the file pUnit }
function RuleLines(const pText, pUnit: string): string;
begin
  var Hits: TArray<string>:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if L.Contains(CRule) and L.Contains(pUnit) then
      Hits:= Hits + [L];
  Result:= string.Join(#10, Hits);
end;

{ a unit with one interface type declaration line }
function DeclUnit(const pName, pDecl: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10'interface'#13#10 + pDecl + #13#10'implementation'#13#10'end.'#13#10;
end;

{ a unit whose one routine declares a local of type pType }
function UserUnit(const pName, pUses, pType: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10'interface'#13#10 + pUses + #13#10'procedure Go;'#13#10'implementation'#13#10 +
    'procedure Go;'#13#10'var'#13#10'  X: ' + pType + ';'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
end;

procedure TDLTV260AnyCaseScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260xfp262');
  try
    Fx.Put('lib\System.pas', DeclUnit('System', ''));
    Fx.Put('lib\Acme.Win.pas', DeclUnit('Acme.Win', 'type'#13#10'  DWORDX = Cardinal;'));
    Fx.Put('lib\uPdfEngine.pas', DeclUnit('uPdfEngine', 'type'#13#10'  DWordX = Cardinal;'));
    Fx.Put('lib\Acme.DBTables.pas', DeclUnit('Acme.DBTables', 'type'#13#10'  TOldTable = class'#13#10'  end;'));
    Fx.Put('src\uProjDecl.pas', DeclUnit('uProjDecl', 'type'#13#10'  TProjThing = class'#13#10'  end;'));
    Fx.Put('src\uShifted.pas', UserUnit('uShifted', 'uses Acme.Win;', 'DWordX'));
    Fx.Put('src\uAliased.pas', UserUnit('uAliased', 'uses DBTables;', 'TOldTable'));
    Fx.Put('src\uNoUses.pas', UserUnit('uNoUses', '', 'DWordX'));
    Fx.Put('src\uMissing.pas', UserUnit('uMissing', 'uses Acme.Win;', 'TProjThing'));
    Fx.Put('src\uMissingShifted.pas', UserUnit('uMissingShifted', 'uses Acme.Win;', 'tprojthing'));
    FRec.Add('project index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.P('proj.sqlite')]).ExitCode = 0, 'the project index failed');
    FRec.Add('library index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]).ExitCode = 0, 'the library index failed');
    var All: string:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.P('proj.sqlite'), '--library-db', Fx.P('lib.sqlite'), '--rule', CRule]).StdOut;
    var Shifted: string:= RuleLines(All, 'uShifted.pas');
    FRec.Add('NEG: a used unit declares the name in another letter case', Shifted = '', Shifted);
    var Aliased: string:= RuleLines(All, 'uAliased.pas');
    FRec.Add('NEG: a scoped unit listed by its short name', Aliased = '', Aliased);
    var NoUses: string:= RuleLines(All, 'uNoUses.pas');
    FRec.Add('PC: no used unit declares it -> every declaring unit is a candidate',
      NoUses.Contains('uPdfEngine') and NoUses.Contains('Acme.Win'), 'got: ' + NoUses);
    var Missing: string:= RuleLines(All, 'uMissing.pas');
    FRec.Add('PC: a truly missing project unit still fires',
      Missing.Contains('''TProjThing'' is declared in unit uProjDecl -- add it to the implementation uses clause'), 'got: ' + All);
    var MissingShifted: string:= RuleLines(All, 'uMissingShifted.pas');
    FRec.Add('PC: a truly missing unit fires for another letter case too', MissingShifted.Contains('is declared in unit uProjDecl'), 'got: ' + All);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260AnyCaseScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260AnyCaseScopeTest.V260AnyCaseScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260AnyCaseScopeCheck', ['project index exit 0', 'library index exit 0',
    'NEG: a used unit declares the name in another letter case', 'NEG: a scoped unit listed by its short name',
    'PC: no used unit declares it -> every declaring unit is a candidate', 'PC: a truly missing project unit still fires',
    'PC: a truly missing unit fires for another letter case too']);
  TDUnitX.RegisterTestFixture(TDLTV260AnyCaseScopeTest);

end.
