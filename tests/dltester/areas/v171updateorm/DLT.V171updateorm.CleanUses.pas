unit DLT.V171updateorm.CleanUses;

/// <summary>2.18: repo update-orm --clean-uses takes the units nothing needs out of the uses lists of the existing units: it finds the
/// index of the project itself, refuses to run without one, and keeps a unit that runs code when the program starts.</summary>
/// <remarks>TDLV318CleanUsesRule runs in-process with a resolver function as the index; TDLV318CleanUses runs the engine over a small project.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Which unit OrmRefreshUses keeps although no name needs it.</summary>
  [TestFixture]
  [Category('v171updateorm')]
  TDLV318CleanUsesRule = class
  public
    /// <summary>A unit of the project with an initialization part stays and the reason is reported; the one without goes.</summary>
    [Test] procedure UnitWithStartCodeStays;
    /// <summary>A unit of the generator's own templates and an RTL unit go although they have an initialization part: the program has them anyway.</summary>
    [Test] procedure TemplateAndRtlUnitsGo;
    /// <summary>A unit hand code needs stays, whatever else goes.</summary>
    [Test] procedure UnitOfHandCodeStays;
  end;

  /// <summary>The option through the engine.</summary>
  [TestFixture]
  [Category('v171updateorm')]
  TDLV318CleanUses = class
  public
    /// <summary>Without an index the option is refused, exit 1, and no unit is written; without the option the run goes on as before.</summary>
    [Test] procedure RefusedWithoutIndex;
    /// <summary>--project finds the index: the dry run lists the removals and writes nothing, --apply writes them, restore --run brings back the bytes.</summary>
    [Test] procedure PreviewApplyUndo;
    /// <summary>Another verb refuses the option.</summary>
    [Test] procedure OtherVerbRefusesIt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.FieldRepo.OrmUses,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CRLF = #13#10;
  MSG_LEN = 1500;
  START_UNITS: array[0..4] of string = ('uRegisters', 'Data.DB', 'IuMicObject', 'System.StrUtils', 'Spring');

function Answer(const pSymbol: string): string;
begin
  Result:= '';
  if pSymbol.StartsWith('@unit:') then
    Result:= pSymbol.Substring('@unit:'.Length)
  else if SameText(pSymbol, 'THandHelper') then
    Result:= 'uHandCode'
  else if pSymbol.StartsWith('@init:') then
  begin
    for var Name: string in START_UNITS do
      if SameText('@init:' + Name, pSymbol) then
        Result:= Name;
  end
  else
    OrmPickUnit(pSymbol, nil, Result);
end;

{ the changes of a refresh, joined with ' | '; pText = the unit after it }
function Changes(const pUses, pImpl: string; out pText: string): string;
var
  List: TArray<string>;
begin
  var Map: TOrmUnitMap:= OrmDefaultUnitMap;
  try
    pText:= OrmRefreshUses('unit uX;' + CRLF + 'interface' + CRLF + 'uses' + CRLF + '  ' + pUses + ';' + CRLF + 'type T = class end;' + CRLF +
      'implementation' + CRLF + pImpl + CRLF + 'end.' + CRLF, Answer, Map, List);
    Result:= string.Join(' | ', List);
  finally
    Map.Free;
  end;
end;

procedure TDLV318CleanUsesRule.UnitWithStartCodeStays;
var
  Text: string;
begin
  Assert.AreEqual('uses -uPlain | uses ?-uRegisters (kept: it runs code when the program starts)', Changes('uRegisters, uPlain', '', Text));
end;

procedure TDLV318CleanUsesRule.TemplateAndRtlUnitsGo;
var
  Text: string;
begin
  Assert.AreEqual('uses -Data.DB | uses -IuMicObject | uses -Spring | uses -System.StrUtils', Changes('Data.DB, IuMicObject, Spring, System.StrUtils', '', Text));
end;

procedure TDLV318CleanUsesRule.UnitOfHandCodeStays;
var
  Text: string;
begin
  { only the implementation needs it: it moves there }
  Assert.AreEqual('uses -uHandCode | uses -uPlain | uses +uHandCode', Changes('uHandCode, uPlain', 'procedure P; begin THandHelper.Create.Free; end;', Text));
  Assert.IsTrue(TRegEx.IsMatch(Text, 'implementation\s+uses\s+uHandCode;'), Text);
end;

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  Assert.AreEqual(0, pR.ExitCode, pWhat + ': ' + Copy(pR.Both, 1, MSG_LEN));
end;

function UnitText(const pName, pBody, pEnd: string): string;
begin
  Result:= 'unit ' + pName + ';' + CRLF + 'interface' + CRLF + pBody + CRLF + 'implementation' + CRLF + pEnd + 'end.' + CRLF;
end;

{ a repository with one table, its generated units, three hand units and a project; the class unit lists all three }
procedure Prepare(pFx: TC4Fx);
begin
  pFx.Put('t.sql', 'CREATE TABLE ONECOL (CODE VARCHAR(10) NOT NULL, CONSTRAINT PK_ONECOL PRIMARY KEY (CODE));' + CRLF);
  Check(TT3.Go(pFx, ['repo', 'init', '--repo', pFx.P('r.dlrepo')]), 'init');
  Check(TT3.Go(pFx, ['repo', 'seed-fb', '--ddl', pFx.P('t.sql'), '--repo', pFx.P('r.dlrepo'), '--apply']), 'seed-fb');
  TDirectory.CreateDirectory(pFx.P('orm'));
  Check(TT3.Go(pFx, ['repo', 'gen-orm', '--repo', pFx.P('r.dlrepo'), '--code-dir', pFx.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-orm');
  pFx.Put('orm\uNeeded.pas', UnitText('uNeeded', 'type' + CRLF + '  THandHelper = class(TObject);', ''));
  pFx.Put('orm\uUnused.pas', UnitText('uUnused', 'const' + CRLF + '  NOBODY_NEEDS_THIS = 1;', ''));
  pFx.Put('orm\uRegisters.pas', UnitText('uRegisters', 'var' + CRLF + '  Started: Boolean;', 'initialization' + CRLF + '  Started:= True;' + CRLF));
  { names of the runtime the generated units use: this small index has no library }
  pFx.Put('orm\uRuntime.pas', UnitText('uRuntime', 'type' + CRLF + '  TMicRuntime = class(TObject);' + CRLF + 'procedure RegisterComponents(const pPage: string; const pClasses: array of TClass);',
    'procedure RegisterComponents(const pPage: string; const pClasses: array of TClass);' + CRLF + 'begin' + CRLF + 'end;' + CRLF));
  var Text: string:= pFx.Text('orm\uONECOL.PAS');
  var M: TMatch:= TRegEx.Match(Text, '(?is)\bimplementation\s+uses\s+');
  Assert.IsTrue(M.Success, 'fixture: implementation uses');
  Text:= Text.Insert(M.Index + M.Length - 1, 'uNeeded, uUnused, uRegisters, uRuntime, ');
  pFx.Put('orm\uONECOL.PAS', TRegEx.Replace(Text, '(?is)\bend\.\s*\z', 'procedure Hand;' + CRLF + 'begin' + CRLF + '  THandHelper.Create.Free;' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF));
  pFx.Put('orm\App.dpr', 'program App;' + CRLF + 'uses' + CRLF + '  uNeeded in ''uNeeded.pas'', uUnused in ''uUnused.pas'', uRegisters in ''uRegisters.pas'', uRuntime in ''uRuntime.pas'',' + CRLF +
    '  iONECOL in ''iONECOL.PAS'', uONECOL in ''uONECOL.PAS'';' + CRLF + 'begin' + CRLF + 'end.' + CRLF);
  pFx.Put('orm\App.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + CRLF + '<PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup>' + CRLF +
    '<ItemGroup><DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile></ItemGroup>' + CRLF + '</Project>' + CRLF);
end;

function Update(pFx: TC4Fx; const pMore: TArray<string>): TDLProcResult;
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', pFx.P('r.dlrepo'), '--code-dir', pFx.P('orm')];
  Result:= TT3.Go(pFx, Args + pMore);
end;

procedure TDLV318CleanUses.RefusedWithoutIndex;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v318cleanusesa');
  try
    Prepare(Fx);
    var Before: string:= Fx.Text('orm\uONECOL.PAS');
    var R: TDLProcResult:= Update(Fx, ['--clean-uses', '--apply', '--no-manifest']);
    Assert.AreEqual(1, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Assert.Contains(R.Both, 'repo update-orm: --clean-uses needs the index of the project');
    Assert.AreEqual(Before, Fx.Text('orm\uONECOL.PAS'));
    R:= Update(Fx, []);
    Check(R, 'control: without the option');
    Assert.Contains(R.Both, 'uses clauses not cleaned: no index');
    Assert.Contains(R.Both, '--clean-uses');
  finally
    Fx.Free;
  end;
end;

procedure TDLV318CleanUses.PreviewApplyUndo;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v318cleanusesb');
  try
    Prepare(Fx);
    Check(TT3.Go(Fx, ['index', '--project', Fx.P('orm\App.dproj'), '--db', Fx.P('orm\_D-RAG\App.sqlite')]), 'index');
    var Before: string:= Fx.Text('orm\uONECOL.PAS');
    var Dry: TDLProcResult:= Update(Fx, ['--clean-uses', '--project', Fx.P('orm\App.dproj')]);
    Check(Dry, 'dry run');
    Assert.Contains(Dry.Both, '  uses -uUnused');
    Assert.Contains(Dry.Both, '  uses ?-uRegisters (kept: it runs code when the program starts)');
    Assert.DoesNotContain(Dry.Both, 'uses -uNeeded');
    Assert.IsTrue(TRegEx.IsMatch(Dry.Both, '(?m)^uses clauses: [1-9]\d* unit\(s\) taken out, \d+ added, [1-9]\d* kept with a reason'), Copy(Dry.Both, 1, MSG_LEN));
    Assert.AreEqual(Before, Fx.Text('orm\uONECOL.PAS'), 'the dry run writes nothing');
    var Run: TDLProcResult:= Update(Fx, ['--clean-uses', '--project', Fx.P('orm\App.dproj'), '--apply', '--run-dir', Fx.P('runs')]);
    Check(Run, 'apply');
    var After: string:= Fx.Text('orm\uONECOL.PAS');
    Assert.DoesNotContain(After, 'uUnused');
    Assert.Contains(After, 'uNeeded');
    Assert.Contains(After, 'uRegisters');
    var Runs: TArray<string>:= TDirectory.GetDirectories(Fx.P('runs'));
    Assert.AreEqual<Integer>(1, Length(Runs), Copy(Run.Both, 1, MSG_LEN));
    Check(TT3.Go(Fx, ['repo', 'restore', '--run', Runs[0], '--repo', Fx.P('r.dlrepo'), '--apply']), 'restore');
    Assert.AreEqual(Before, Fx.Text('orm\uONECOL.PAS'), 'the undo brings back the same bytes');
  finally
    Fx.Free;
  end;
end;

procedure TDLV318CleanUses.OtherVerbRefusesIt;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v318cleanusesc');
  try
    var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'gen-orm', '--repo', Fx.P('r.dlrepo'), '--code-dir', Fx.P('orm'), '--clean-uses']);
    Assert.AreEqual(3, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Assert.Contains(R.Both, 'unknown option --clean-uses for repo gen-orm');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV318CleanUsesRule);
  TDUnitX.RegisterTestFixture(TDLV318CleanUses);

end.
