unit DLT.V311refact.Names;

/// <summary>2.11 REFACT311: one check of a name (DRagLint.Core.DelphiName) for all refactorings.</summary>
/// <remarks>Category v311refact. The table of characters was measured with the compiler, see the remarks of DRagLint.Core.DelphiName.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The check itself, a guard over the sources of the refactorings, and the refactorings on names outside ASCII.</summary>
  [TestFixture]
  [Category('v311refact')]
  TDLV311NamesTest = class
  strict private
    FWork: string;
    class procedure PutProject(const pDir: string; pWide: Boolean);
    class function PlanOf(const pDir: string; const pArgs: TArray<string>; pWide: Boolean): string;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>What a name is.</summary>
    /// <param name="pText">The text; \uXXXX is a character.</param>
    /// <param name="pIsName">What the compiler says, but for the two characters nobody sees.</param>
    [Test]
    [TestCase('plain', 'Alpha_1,True')]
    [TestCase('umlaut', '\u00D6ffne,True')]
    [TestCase('Cyrillic', '\u041D\u0443,True')]
    [TestCase('Chinese', '\u4E2D,True')]
    [TestCase('a currency sign', '\u20ACuro,True')]
    [TestCase('a control character of the upper half', 'A\u0085b,True')]
    [TestCase('a combining mark first', '\u0301a,True')]
    [TestCase('an Arabic digit first', '\u0661b,True')]
    [TestCase('a full-width digit inside', 'a\uFF11,True')]
    [TestCase('a full-width digit first', '\uFF11a,False')]
    [TestCase('a digit first', '1a,False')]
    [TestCase('empty', ',False')]
    [TestCase('a blank', 'a b,False')]
    [TestCase('the ideographic space', 'a\u3000b,False')]
    [TestCase('a hard space', 'a\u00A0b,False')]
    [TestCase('a byte order mark', '\uFEFFa,False')]
    [TestCase('two surrogates', 'a\uD83D\uDE00,False')]
    [TestCase('a hyphen', 'a-b,False')]
    [TestCase('a dot', 'a.b,False')]
    [TestCase('a reserved word', 'Begin,False')]
    [TestCase('escaped', '&Begin,True')]
    [TestCase('a lone escape', '&,False')]
    [TestCase('a directive', 'read,True')]
    procedure IsDelphiName_AsTheCompiler(const pText: string; pIsName: Boolean);
    /// <summary>A dotted name needs a name in each part.</summary>
    [Test] procedure IsDelphiName_WithDots;
    /// <summary>A comma between type arguments does not part two entries of a heritage list.</summary>
    [Test] procedure HeritageTypes_KeepTypeArguments;
    /// <summary>TNameRegEx: a letter outside ASCII belongs to the name, a plain text is searched as TRegEx does.</summary>
    [Test] procedure NameRegEx_KnowsLetters;
    /// <summary>No refactoring has a check of its own: neither TRegEx nor a set of ASCII letters nor IsValidIdent.</summary>
    [Test] procedure Sources_UseTheCommonCheck;
    /// <summary>A refactoring gives the same plan for a project whose names have letters outside ASCII.</summary>
    /// <param name="pArgs">The verb and its arguments, with blanks between; {D} is the folder.</param>
    [Test]
    [TestCase('narrow-param', 'narrow-param --routine Box.Baexr --library-db none --preview-json')]
    [TestCase('cycles', 'cycles --plan --library-db none')]
    [TestCase('lazy-init', 'lazy-init --unit Box --library-db none --preview-json')]
    [TestCase('extract-method', 'extract-method --in {D}\Box.pas --from-line 26 --to-line 27 --name Aextrakt --preview-json')]
    [TestCase('create-overload', 'create-overload --name Box.Soexm --signature aexz:string --body-args 1 --library-db none --preview-json')]
    [TestCase('move-member', 'move-member --name Box.Soexm --to-unit CyB --library-db none --preview-json')]
    procedure Letters_GiveTheSamePlan(const pArgs: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.DelphiName,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v311refact';
  { aex, oex ... stand for one letter outside ASCII in the wide project }
  LETTERS: array[0..4] of array[0..1] of string = (('Aex', #$00C4), ('aex', #$00E4), ('Oex', #$00D6), ('oex', #$00F6), ('ssx', #$00DF));
  BOX = 'unit Box;~interface~uses System.Classes;~type~  TBase = class~  public~    Oexl: Integer;~    Groexssxe: Integer;~  end;~  TSoexhn = class(TBase)~  end;~' +
    'procedure Baexr(aexlt: TSoexhn);~function Soexm(aexa: Integer): Integer;~var~  GAexList: TStringList;~implementation~' +
    'procedure Baexr(aexlt: TSoexhn);~begin~  aexlt.Oexl:= aexlt.Groexssxe;~end;~' +
    '~~~function Soexm(aexa: Integer): Integer;~begin~  Result:= aexa + 1;~  Result:= Result * 2;~end;~' +
    'initialization~  GAexList:= TStringList.Create;~  GAexList.LoadFromFile(''x.txt'');~finalization~  GAexList.Free;~end.~';
  CY_A = 'unit CyA;~interface~uses CyB;~type~  TAexA = class~    Naechx: TOexB;~    function Zaexhl: Integer;~  end;~const~  Kaexse = 5;~implementation~' +
    'function TAexA.Zaexhl: Integer;~begin~  Result:= Naechx.Oexffne;~end;~end.~';
  CY_B = 'unit CyB;~interface~type~  TOexB = class~    function Oexffne: Integer;~  end;~implementation~uses CyA;~function TOexB.Oexffne: Integer;~begin~  Result:= CyA.Kaexse;~end;~end.~';
  APP_DPR = 'program App;~uses~  Box in ''Box.pas'',~  CyA in ''CyA.pas'',~  CyB in ''CyB.pas'';~var S: TSoexhn;~begin~  S:= TSoexhn.Create;~  Baexr(S);~end.~';
  APP_DPROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>App.dpr</MainSource>' +
    '<Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win64</Platform></PropertyGroup><ItemGroup>' +
    '<DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="Box.pas"/>' +
    '<DCCReference Include="CyA.pas"/><DCCReference Include="CyB.pas"/></ItemGroup></Project>';

{ \uXXXX as in a TestCase and in the output of the engine }
function Decoded(const pText: string): string;
begin
  Result:= pText;
  for var Found: TMatch in TRegEx.Matches(pText, '\\u([0-9A-Fa-f]{4})') do
    Result:= Result.Replace(Found.Value, Char(StrToInt('$' + Found.Groups[1].Value)));
end;

function Lettered(const pText: string; pWide: Boolean): string;
begin
  Result:= pText;
  if pWide then
    for var I: Integer:= Low(LETTERS) to High(LETTERS) do Result:= StringReplace(Result, LETTERS[I][0], LETTERS[I][1], [rfReplaceAll]);
end;

procedure TDLV311NamesTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLV311NamesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV311NamesTest.IsDelphiName_AsTheCompiler(const pText: string; pIsName: Boolean);
begin
  var Name: string:= Decoded(pText);
  Assert.AreEqual(pIsName, IsDelphiName(Name), DelphiNameFault(Name));
  Assert.AreEqual(pIsName, DelphiNameFault(Name) = '');
end;

procedure TDLV311NamesTest.IsDelphiName_WithDots;
begin
  Assert.IsTrue(IsDelphiName('Vcl.Forms', True));
  Assert.IsFalse(IsDelphiName('Vcl.', True));
  Assert.IsFalse(IsDelphiName('Vcl..Forms', True));
  Assert.IsFalse(IsDelphiName('Vcl.end', True));
  Assert.AreEqual('"end" is not a name: a reserved word; "&" before it makes it one', DelphiNameFault('Vcl.end', True));
end;

procedure TDLV311NamesTest.HeritageTypes_KeepTypeArguments;
begin
  Assert.AreEqual('TBase<A, B<C, D>>|IFoo|X.IBar<Integer, string>', string.Join('|', HeritageTypes(' TBase<A, B<C, D>> ,IFoo, X.IBar<Integer, string>')));
  Assert.AreEqual<Integer>(0, Length(HeritageTypes('')));
end;

procedure TDLV311NamesTest.NameRegEx_KnowsLetters;
const
  WIDE = 'K'#$00E4'se:= K'#$0085'x;';
  PLAIN = 'Kaese:= 1;';
  PATTERN = '^(\w+)';
begin
  Assert.AreEqual('K'#$00E4'se', TNameRegEx.Match(WIDE, PATTERN).Groups[1].Value);
  Assert.IsFalse(TNameRegEx.IsMatch(WIDE, '\bK\b'), 'K is a part of a name, also before a character of the upper control range');
  Assert.IsTrue(TRegEx.IsMatch(WIDE, '\bK\b'), 'control: TRegEx takes it for the name');
  Assert.AreEqual(TRegEx.Match(PLAIN, PATTERN).Value, TNameRegEx.Match(PLAIN, PATTERN).Value);
  var Both: TNameRegEx:= TNameRegEx.Create(PATTERN);
  Assert.AreEqual('Kaese', Both.Match(PLAIN).Value);
  Assert.AreEqual('K'#$00E4'se', Both.Match(WIDE).Value, 'one instance, both kinds of text');
  Assert.IsTrue(TNameRegEx.IsMatch('MS '#$30B4#$30B7, '[^\x20-\x7E]'), 'a pattern that asks for characters outside ASCII');
  Assert.IsTrue(TNameRegEx.IsMatch('Open'#$2026, '[.\x{2026}]\z'), 'a sign by its code, right after a name');
end;

{ The first line of a source that checks names on its own; '' when there is none. }
function OwnCheck(const pText: string): string;
const
  { TRegEx on its own, a set with the ASCII letters and the underscore, the check of the RTL }
  OWN = '\bTRegEx\s*\.|''a''\s*\.\.\s*''z''.*''_''|\bIsValidIdent\s*\(';
begin
  Result:= '';
  var LineComment: TRegEx:= TRegEx.Create('(^|\s)//.*$');
  var OwnPattern: TRegEx:= TRegEx.Create(OWN);
  var OwnRegEx: TRegEx:= TRegEx.Create('\bTRegEx\s*\.');
  var HasAlias: Boolean:= pText.Contains('DRagLint.Core.NameRegEx'); { there TRegEx is TNameRegEx }
  for var Line: string in pText.Replace(#13, '').Split([#10]) do
  begin
    var Code: string:= LineComment.Replace(Line, '');
    if HasAlias then Code:= OwnRegEx.Replace(Code, '');
    if not Code.Contains('NamePattern(') and OwnPattern.IsMatch(Code) then Exit(Line.Trim);
  end;
end;

procedure TDLV311NamesTest.Sources_UseTheCommonCheck;
const
  { these sets are no names of the source: keywords of SQL, ids of a drawing, the letters a set of SQL-safe characters may have; the marker hash
    may not change, and knows the other letters already, as FontCode does; the last four only write about TRegEx in a text or a comment }
  OTHER_SETS: array[0..8] of string = ('DRagLint.Lint.IndexRuleRun.pas', 'DRagLint.Graph.Rationale.pas', 'DRagLint.Lint.TaintRules.pas', 'DRagLint.Lint.MarkerHash.pas', 'DRagLint.Report.FontCode.pas',
    'DRagLint.Lint.RuleCatalog.pas', 'DRagLint.V156.TAINTEXC.pas', 'DRagLint.V210.RegexInLoop.pas', 'DRagLint.V300.RegexPerCall.pas');
begin
  { positive control: each of the three shapes is seen, the allowed ones are not }
  Assert.AreNotEqual('', OwnCheck('  if TRegEx.IsMatch(S, ''\bX\b'') then'));
  Assert.AreNotEqual('', OwnCheck('  while CharInSet(C, [''A''..''Z'', ''a''..''z'', ''0''..''9'', ''_'']) do'));
  Assert.AreNotEqual('', OwnCheck('  if not IsValidIdent(Name) then'));
  Assert.AreEqual('', OwnCheck('  if TNameRegEx.IsMatch(S, ''\bX\b'') and IsNameChar(C) then // TRegEx.IsMatch'));
  Assert.AreEqual('', OwnCheck('uses System.RegularExpressions, DRagLint.Core.NameRegEx;'#10'  if TRegEx.IsMatch(S, ''\bX\b'') then'));
  Assert.AreNotEqual('', OwnCheck('uses DRagLint.Core.NameRegEx;'#10'  if TRegEx.IsMatch(S, X) or not IsValidIdent(Name) then'));
  var Paths: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('src\refactor'), '*.pas') + TDirectory.GetFiles(TDLPaths.Repo('src\report'), '*.pas') +
    TDirectory.GetFiles(TDLPaths.Repo('src\lsp'), '*.pas') + TDirectory.GetFiles(TDLPaths.Repo('src\diagnostics'), '*.pas') +
    TDirectory.GetFiles(TDLPaths.Repo('src\lint'), '*.pas', TSearchOption.soAllDirectories) + [TDLPaths.Repo('src\cli\DRagLint.CLI.CycleFix.pas')];
  Assert.IsTrue(Length(Paths) > 300, 'the units are there');
  var Bad: string:= '';
  for var Path: string in Paths do
  begin
    if MatchText(ExtractFileName(Path), OTHER_SETS) then Continue;
    var Line: string:= OwnCheck(TFile.ReadAllText(Path));
    if Line <> '' then Bad:= Bad + sLineBreak + ExtractFileName(Path) + ': ' + Line;
  end;
  Assert.AreEqual('', Bad, 'use TNameRegEx, IsNameChar and IsDelphiName');
end;

class procedure TDLV311NamesTest.PutProject(const pDir: string; pWide: Boolean);

  procedure Put(const pName, pText: string);
  begin
    TFile.WriteAllText(TPath.Combine(pDir, pName), Lettered(pText.Replace('~', #13#10), pWide), TEncoding.UTF8);
  end;

begin
  TDirectory.CreateDirectory(pDir);
  Put('Box.pas', BOX);
  Put('CyA.pas', CY_A);
  Put('CyB.pas', CY_B);
  Put('App.dpr', APP_DPR);
  Put('App.dproj', APP_DPROJ);
  var Run: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(pDir, 'App.dproj'), '--db', TPath.Combine(pDir, 'a.sqlite'), '--library-db', 'none'], pDir);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

{ The answer of the verb with the names of the plain project; what depends on the bytes of a name is left out. }
class function TDLV311NamesTest.PlanOf(const pDir: string; const pArgs: TArray<string>; pWide: Boolean): string;
begin
  var Args: TArray<string>:= nil;
  for var Arg: string in pArgs do Args:= Args + [Lettered(Arg, pWide).Replace('{D}', pDir)];
  Args:= Args + ['--db', TPath.Combine(pDir, 'a.sqlite')];
  if pArgs[0] <> 'cycles' then Args:= Args + ['--project', TPath.Combine(pDir, 'App.dproj')];
  var Run: TDLRunResult:= TDLEngine.Run(Args, pDir);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Result:= Decoded(Run.StdOut).Replace(pDir.Replace('\', '\\'), '{D}').Replace(pDir, '{D}');
  for var I: Integer:= Low(LETTERS) to High(LETTERS) do Result:= StringReplace(Result, LETTERS[I][1], LETTERS[I][0], [rfReplaceAll]);
  Result:= TRegEx.Replace(Result, '\s+', ' '); { a text report breaks its lines by length }
end;

procedure TDLV311NamesTest.Letters_GiveTheSamePlan(const pArgs: string);
begin
  { one folder for both: the order of the files in a plan depends on their paths }
  var Dir: string:= TPath.Combine(FWork, 'p');
  var Args: TArray<string>:= pArgs.Split([' ']);
  PutProject(Dir, False);
  var Expected: string:= PlanOf(Dir, Args, False);
  TDirectory.Delete(Dir, True);
  PutProject(Dir, True);
  if Args[0] <> 'cycles' then Assert.Contains(Expected, '"hunks"', False, 'control: the plain project has a plan');
  Assert.AreEqual(Expected, PlanOf(Dir, Args, True));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311NamesTest);

end.
