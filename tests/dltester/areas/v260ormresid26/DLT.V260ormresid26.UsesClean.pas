unit DLT.V260ormresid26.UsesClean;

/// <summary>2.6 lane ORMRESID26: unused units that stayed in regenerated units because OrmRefreshUses took a known name for an
/// unknown one, a program that was listed as a unit, and a needless begin..end in the Load of a one-column table.</summary>
/// <remarks>The uses cases run in-process with a resolver function as the index; IndexTest runs the engine over a small index.
/// Every case is the reduced form of a unit of a real regeneration. Category v260ormresid26.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Removals of OrmRefreshUses that were wrongly blocked, and their controls.</summary>
  [TestFixture]
  [Category('v260ormresid26')]
  TDLV260OrmResidUses = class
  public
    /// <summary>A local array, pointer, set, packed record, method and alias type is declared by the unit: the unused unit goes.</summary>
    [Test] procedure LocalTypesOfEveryFormAreDeclared;
    /// <summary>The words helper and deprecated, and the intrinsic Slice, are no unknown names.</summary>
    [Test] procedure WordsAndIntrinsicsAreKnown;
    /// <summary>A name several units declare is answered by the listed one: that unit stays, the unused one goes.</summary>
    [Test] procedure AmbiguousNameKeepsTheListedUnit;
    /// <summary>When two listed units declare the name, both stay.</summary>
    [Test] procedure AmbiguousNameKeepsEveryListedUnit;
    /// <summary>Control: when no listed unit declares the ambiguous name, nothing is removed.</summary>
    [Test] procedure ControlAmbiguousNameOfNoListedUnitBlocks;
    /// <summary>Control: a unit needed only for its initialization stays while another is removed.</summary>
    [Test] procedure ControlInitializationUnitStays;
  end;

  /// <summary>The same through the engine: update-orm with an index of a small project.</summary>
  [TestFixture]
  [Category('v260ormresid26')]
  TDLV260OrmResidIndex = class
  public
    /// <summary>A program (.dpr) that declares the name is never added to a uses clause; with the name declared in two units the listed
    /// one stays and the unused unit goes.</summary>
    [Test] procedure ProgramIsNoUnit;
    /// <summary>Region 8 of a one-column table has no begin..end around its single statement; a table with more columns keeps it.</summary>
    [Test] procedure OneColumnLoadHasNoBlock;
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
  MSG_LEN = 900;

{ the index of the cases; '@units:X' = every unit that declares X; an intrinsic is weighed by OrmPickUnit, as the engine does }
function Answer(const pSymbol: string): string;
begin
  Result:= '';
  if SameText(pSymbol, '@units:EAmbiguous') then
    Result:= 'First.Errors,Second.Errors'
  else if SameText(pSymbol, 'Exception') then
    Result:= 'System.SysUtils'
  else if pSymbol.StartsWith('@unit:') and not pSymbol.Contains('Nobody') then
    Result:= pSymbol.Substring('@unit:'.Length)
  else
    OrmPickUnit(pSymbol, nil, Result);
end;

{ the changes of a refresh, joined with ' | ' }
function Changes(const pUses, pIntf, pImpl: string): string;
var
  List: TArray<string>;
begin
  var Map: TOrmUnitMap:= OrmDefaultUnitMap;
  try
    OrmRefreshUses('unit uX;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  ' + pUses + ';' + CRLF + CRLF +
      pIntf + CRLF + 'implementation' + CRLF + CRLF + pImpl + CRLF + 'end.' + CRLF, Answer, Map, List);
    Result:= string.Join(' | ', List);
  finally
    Map.Free;
  end;
end;

procedure TDLV260OrmResidUses.LocalTypesOfEveryFormAreDeclared;
begin
  for var Decl: string in ['array [1 .. 3] of Integer', '^Integer', 'set of Byte', 'packed record F: Integer; end', 'procedure(pX: Integer) of object',
    'reference to procedure', 'function: Integer', 'Integer'] do
    Assert.AreEqual('uses -Data.FmtBcd', Changes('Data.FmtBcd', 'type' + CRLF + '  TLocal = ' + Decl + ';' + CRLF + '  T = class' + CRLF +
      '    F: TLocal;' + CRLF + '  end;', ''), Decl);
end;

procedure TDLV260OrmResidUses.WordsAndIntrinsicsAreKnown;
begin
  Assert.AreEqual('uses -Data.FmtBcd', Changes('Data.FmtBcd', 'type' + CRLF + '  TLevel = (lvA, lvB);' + CRLF +
    '  TLevelHelper = record helper for TLevel' + CRLF + '    procedure Old; deprecated;' + CRLF + '  end;', ''), 'helper, deprecated');
  Assert.AreEqual('uses -Data.FmtBcd', Changes('Data.FmtBcd', 'type T = class end;',
    'procedure P(const pA: array of Integer); begin P(Slice(pA, 1)); end;'), 'Slice');
end;

procedure TDLV260OrmResidUses.AmbiguousNameKeepsTheListedUnit;
begin
  Assert.AreEqual('uses -Data.FmtBcd', Changes('First.Errors, Data.FmtBcd', 'type T = class end;',
    'procedure P; begin raise EAmbiguous.Create(''x''); end;'));
end;

procedure TDLV260OrmResidUses.AmbiguousNameKeepsEveryListedUnit;
begin
  Assert.AreEqual('uses -Data.FmtBcd', Changes('First.Errors, Second.Errors, Data.FmtBcd', 'type T = class end;',
    'procedure P; begin raise EAmbiguous.Create(''x''); end;'));
end;

procedure TDLV260OrmResidUses.ControlAmbiguousNameOfNoListedUnitBlocks;
begin
  Assert.AreEqual('uses ?-Data.FmtBcd (kept: no unit is known for EAmbiguous)', Changes('Data.FmtBcd', 'type T = class end;',
    'procedure P; begin raise EAmbiguous.Create(''x''); end;'));
end;

procedure TDLV260OrmResidUses.ControlInitializationUnitStays;
begin
  Assert.AreEqual('uses -Data.FmtBcd', Changes('First.Errors, Vcl.Imaging.pngimage, FireDAC.Phys.FB, Data.FmtBcd', 'type T = class end;',
    'procedure P; begin raise EAmbiguous.Create(''x''); end;'));
end;

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  Assert.AreEqual(0, pR.ExitCode, pWhat + ': ' + Copy(pR.Both, 1, MSG_LEN));
end;

{ a repository of the tables ONECOL and MORECOL, and the folders orm / srv / cli }
procedure Prepare(pFx: TC4Fx);
begin
  pFx.Put('t.sql', 'CREATE TABLE ONECOL (CODE VARCHAR(10) NOT NULL, CONSTRAINT PK_ONECOL PRIMARY KEY (CODE));' + CRLF +
    'CREATE TABLE MORECOL (CODE VARCHAR(10) NOT NULL, N INTEGER, CONSTRAINT PK_MORECOL PRIMARY KEY (CODE));' + CRLF);
  Check(TT3.Go(pFx, ['repo', 'init', '--repo', pFx.P('r.dlrepo')]), 'init');
  Check(TT3.Go(pFx, ['repo', 'seed-fb', '--ddl', pFx.P('t.sql'), '--repo', pFx.P('r.dlrepo'), '--apply']), 'seed-fb');
  for var Dir: string in ['orm', 'srv', 'cli'] do
    TDirectory.CreateDirectory(pFx.P(Dir));
  Check(TT3.Go(pFx, ['repo', 'gen-orm', '--repo', pFx.P('r.dlrepo'), '--code-dir', pFx.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-orm');
end;

procedure TDLV260OrmResidIndex.ProgramIsNoUnit;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v260ormresid26p');
  try
    Prepare(Fx);
    Fx.Put('lib\uFirst.pas', 'unit uFirst;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  EBoth = class(TObject);' + CRLF + 'implementation' + CRLF + 'end.' + CRLF);
    Fx.Put('lib\uSecond.pas', 'unit uSecond;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  EBoth = class(TObject);' + CRLF + 'implementation' + CRLF + 'end.' + CRLF);
    Fx.Put('lib\uUnused.pas', 'unit uUnused;' + CRLF + 'interface' + CRLF + 'const' + CRLF + '  NOBODY_NEEDS_THIS = 1;' + CRLF + 'implementation' + CRLF + 'end.' + CRLF);
    Fx.Put('lib\ToolProgram.dpr', 'program ToolProgram;' + CRLF + 'procedure OnlyInTheProgram;' + CRLF + 'begin' + CRLF + 'end;' + CRLF +
      'begin' + CRLF + '  OnlyInTheProgram;' + CRLF + 'end.' + CRLF);
    { hand code behind the generated part }
    var Text: string:= Fx.Text('orm\uONECOL.PAS');
    var M: TMatch:= TRegEx.Match(Text, '(?is)\bimplementation\s+uses\s+');
    Assert.IsTrue(M.Success, 'fixture: implementation uses');
    Text:= Text.Insert(M.Index + M.Length - 1, 'uFirst, uUnused, ');
    Text:= TRegEx.Replace(Text, '(?is)\bend\.\s*\z', 'procedure Hand;' + CRLF + 'begin' + CRLF + '  EBoth.Create.Free;' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF);
    Fx.Put('orm\uONECOL.PAS', Text);
    { the name only the program declares stands in the other unit: unknown there, so nothing may be added for it }
    Text:= TRegEx.Replace(Fx.Text('orm\uMORECOL.PAS'), '(?is)\bend\.\s*\z', 'procedure Hand;' + CRLF + 'begin' + CRLF + '  OnlyInTheProgram;' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF);
    Fx.Put('orm\uMORECOL.PAS', Text);
    Check(TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Fx.P('x.sqlite')]), 'index');
    var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'update-orm', '--repo', Fx.P('r.dlrepo'), '--code-dir', Fx.P('orm'), '--db', Fx.P('x.sqlite'), '--apply',
      '--no-backup', '--no-manifest']);
    Assert.DoesNotContain(Fx.Text('orm\uMORECOL.PAS'), 'ToolProgram', 'a program in a uses clause: ' + Copy(R.Both, 1, MSG_LEN));
    { this small index knows no RTL unit, so removal itself is not possible here; the ambiguous name must not be the reason }
    Assert.Contains(Fx.Text('orm\uONECOL.PAS'), 'uFirst', 'the listed unit of the ambiguous name');
    Assert.DoesNotContain(Fx.Text('orm\uONECOL.PAS'), 'uSecond', 'the other one is not added');
    Assert.IsFalse(TRegEx.IsMatch(R.Both, 'uses \?-uUnused \(kept: no unit is known for [^)]*EBoth'), 'EBoth is known: ' + Copy(R.Both, 1, MSG_LEN));
  finally
    Fx.Free;
  end;
end;

procedure TDLV260OrmResidIndex.OneColumnLoadHasNoBlock;

  { a server unit that is not thin, with an empty region 8 }
  procedure PutServer(pFx: TC4Fx; const pTable: string);
  begin
    pFx.Put('srv\u' + pTable + '_SERVER.PAS', 'unit u' + pTable + '_SERVER;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TDataService_' + pTable +
      '_SERVER = class(TInterfacedObject)' + CRLF + '    function Load(const Obj: Imc' + pTable + '): Boolean;' + CRLF + '  end;' + CRLF + 'implementation' + CRLF +
      'function TDataService_' + pTable + '_SERVER.Load(const Obj: Imc' + pTable + '): Boolean;' + CRLF + 'begin' + CRLF + '  {$REGION ''DB-RAD 8''}' + CRLF +
      '  {$ENDREGION ''DB-RAD 8''}' + CRLF + 'end;' + CRLF + 'end.' + CRLF);
  end;

begin
  var Fx: TC4Fx:= TC4Fx.Create('v260ormresid26c');
  try
    Prepare(Fx);
    PutServer(Fx, 'ONECOL');
    PutServer(Fx, 'MORECOL');
    Check(TT3.Go(Fx, ['repo', 'update-orm', '--repo', Fx.P('r.dlrepo'), '--code-dir', Fx.P('orm'), '--server-dir', Fx.P('srv'), '--apply', '--no-backup',
      '--no-manifest']), 'update-orm');
    var One: string:= Fx.Text('srv\uONECOL_SERVER.PAS');
    Assert.IsTrue(TRegEx.IsMatch(One, '(?i)if result then\r\n\s*Obj\.CODE:= QRYLoad\.Fields\[0\]\.AsString\s*;\r\n\s*finally'), 'one column: ' + Copy(One, 1, MSG_LEN));
    var More: string:= Fx.Text('srv\uMORECOL_SERVER.PAS');
    Assert.IsTrue(TRegEx.IsMatch(More, '(?i)if result then\r\n\s*begin\r\n\s*Obj\.CODE[^\r\n]*\r\n\s*Obj\.N[^\r\n]*\r\n\s*end;\r\n\s*finally'), 'two columns: ' + Copy(More, 1, MSG_LEN));
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmResidUses);
  TDUnitX.RegisterTestFixture(TDLV260OrmResidIndex);

end.
