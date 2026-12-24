unit DLT.V250ormuses25.AddedUnits;

/// <summary>2.5 lane ORMUSES25: with an index (--db) update-orm added units that broke the compile: a program (F2613), and a second
/// unit for a name a listed unit already declares (the added one came last, so its routine won: E2034 at BoolToStr).</summary>
/// <remarks>Both cases run the engine over small indexes; the units they stand for are from a real regeneration.
/// Category v250ormuses25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What update-orm --db adds to a uses clause.</summary>
  [TestFixture]
  [Category('v250ormuses25')]
  TDLV250OrmUsesAdded = class
  public
    /// <summary>A program (.dpr) or package that declares the name is never added; control: a unit that declares another name is.</summary>
    [Test] procedure ProgramIsNoUnit;
    /// <summary>A name a listed unit declares (in the library index) adds no project unit that declares it too.</summary>
    [Test] procedure ListedDeclarerAddsNoOtherUnit;
    /// <summary>Control: with no listed unit that declares the name, the project unit is added, as before.</summary>
    [Test] procedure ControlUnlistedDeclarerIsAdded;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CRLF = #13#10;
  MSG_LEN = 900;

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  Assert.AreEqual(0, pR.ExitCode, pWhat + ': ' + Copy(pR.Both, 1, MSG_LEN));
end;

{ a unit pName whose interface declares the routine pRoutine }
function UnitWith(const pName, pRoutine: string): string;
begin
  Result:= 'unit ' + pName + ';' + CRLF + 'interface' + CRLF + 'procedure ' + pRoutine + ';' + CRLF + 'implementation' + CRLF +
    'procedure ' + pRoutine + ';' + CRLF + 'begin' + CRLF + 'end;' + CRLF + 'end.' + CRLF;
end;

{ Generates uONET, lists pListed in its implementation uses and calls pCalls in a hand routine, indexes project\ (--db) and library\
  (--library-db), runs update-orm and returns the unit's text. }
function Refreshed(pFx: TC4Fx; const pListed, pCalls: string): string;
begin
  pFx.Put('t.sql', 'CREATE TABLE ONET (CODE VARCHAR(10) NOT NULL, N INTEGER, CONSTRAINT PK_ONET PRIMARY KEY (CODE));' + CRLF);
  Check(TT3.Go(pFx, ['repo', 'init', '--repo', pFx.P('r.dlrepo')]), 'init');
  Check(TT3.Go(pFx, ['repo', 'seed-fb', '--ddl', pFx.P('t.sql'), '--repo', pFx.P('r.dlrepo'), '--apply']), 'seed-fb');
  TDirectory.CreateDirectory(pFx.P('orm'));
  Check(TT3.Go(pFx, ['repo', 'gen-orm', '--repo', pFx.P('r.dlrepo'), '--code-dir', pFx.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-orm');
  var Text: string:= pFx.Text('orm\uONET.PAS');
  if pListed <> '' then
  begin
    var M: TMatch:= TRegEx.Match(Text, '(?is)\bimplementation\s+uses\s+');
    Assert.IsTrue(M.Success, 'fixture: implementation uses');
    Text:= Text.Insert(M.Index + M.Length - 1, pListed + ', ');
  end;
  pFx.Put('orm\uONET.PAS', TRegEx.Replace(Text, '(?is)\bend\.\s*\z', 'procedure Hand;' + CRLF + 'begin' + CRLF + '  ' + pCalls + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF));
  Check(TT3.Go(pFx, ['index', pFx.P('project'), '--db', pFx.P('project.sqlite')]), 'index project');
  Check(TT3.Go(pFx, ['index', pFx.P('library'), '--db', pFx.P('library.sqlite')]), 'index library');
  Check(TT3.Go(pFx, ['repo', 'update-orm', '--repo', pFx.P('r.dlrepo'), '--code-dir', pFx.P('orm'), '--db', pFx.P('project.sqlite'),
    '--library-db', pFx.P('library.sqlite'), '--apply', '--no-backup', '--no-manifest']), 'update-orm');
  Result:= pFx.Text('orm\uONET.PAS');
end;

procedure TDLV250OrmUsesAdded.ProgramIsNoUnit;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v250ormuses25p');
  try
    Fx.Put('project\ToolProgram.dpr', 'program ToolProgram;' + CRLF + 'procedure OnlyInTheProgram;' + CRLF + 'begin' + CRLF + 'end;' + CRLF +
      'begin' + CRLF + '  OnlyInTheProgram;' + CRLF + 'end.' + CRLF);
    Fx.Put('project\uReal.pas', UnitWith('uReal', 'InTheUnit'));
    Fx.Put('library\uLib.pas', UnitWith('uLib', 'InTheLibrary'));
    var Text: string:= Refreshed(Fx, '', 'OnlyInTheProgram; InTheUnit;');
    Assert.DoesNotContain(Text, 'ToolProgram', 'a program in a uses clause');
    Assert.Contains(Text, 'uReal', 'control: the unit is added');
  finally
    Fx.Free;
  end;
end;

procedure TDLV250OrmUsesAdded.ListedDeclarerAddsNoOtherUnit;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v250ormuses25l');
  try
    Fx.Put('project\uProjectBasics.pas', UnitWith('uProjectBasics', 'TwiceDeclared'));
    Fx.Put('library\uLibBasics.pas', UnitWith('uLibBasics', 'TwiceDeclared'));
    var Text: string:= Refreshed(Fx, 'uLibBasics', 'TwiceDeclared;');
    Assert.DoesNotContain(Text, 'uProjectBasics', 'a second unit for the name');
    Assert.Contains(Text, 'uLibBasics', 'the listed unit stays');
  finally
    Fx.Free;
  end;
end;

procedure TDLV250OrmUsesAdded.ControlUnlistedDeclarerIsAdded;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v250ormuses25c');
  try
    Fx.Put('project\uProjectBasics.pas', UnitWith('uProjectBasics', 'TwiceDeclared'));
    Fx.Put('library\uLibBasics.pas', UnitWith('uLibBasics', 'TwiceDeclared'));
    Assert.Contains(Refreshed(Fx, '', 'TwiceDeclared;'), 'uProjectBasics', 'the project index answers first');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmUsesAdded);

end.
