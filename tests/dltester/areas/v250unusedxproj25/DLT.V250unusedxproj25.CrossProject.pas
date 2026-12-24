unit DLT.V250unusedxproj25.CrossProject;

/// <summary>2.5 UNUSEDXPROJ25 (controller ruling after UNUSEDSHARED24): an unused-unit-in-uses row in a SHARED host
/// (outside every project folder of the index) whose removed unit has an initialization stays 'certain' when every
/// project of the manifest that compiles the host also keeps the removed unit linked through another unit, so the
/// initialization still runs in every consumer. One consumer that would drop the unit keeps the row 'possible'
/// (shared-unit, naming that project). With no other consumer in the manifest the row is 'possible' as before.</summary>
/// <remarks>One scratch tree: xp\common\uShHost.pas is the shared host, xp\lib\ holds the used units, xp\appA and
/// xp\appB are the two consumer projects (each .dpr names the host; each .dproj is a manifest section, indexed as a
/// project, so its index carries a project tag). Two manifests: two.json lists AppA and AppB,
/// one.json lists AppA only (the single-project control). Both sections are indexed by the lane engine; AppA is linted
/// once per manifest (--json). uRegBoth is anchored in both projects, uRegOne in AppA only. Controls (json_parsed,
/// the single-project rows) keep every assertion from passing vacuously. Category v250unusedxproj25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Cross-project anchor check of unused-unit-in-uses in a shared host.</summary>
  [TestFixture]
  [Category('v250unusedxproj25')]
  TDLTV250unusedxproj25CrossProjectTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes both projects and lints AppA under both manifests.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250unusedxproj25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

const
  RULE_UU = 'unused-unit-in-uses';
  CRLF = #13#10;
  HOST = 'uShHost.pas';
  SHARED_CODE = 'shared-unit';

  IDS: array[0..6] of string = ('indexed_both', 'json_parsed', 'two_both_linked_certain',
    'two_both_linked_names_projects', 'two_one_drops_possible', 'single_linked_possible', 'single_drops_possible');

type
  /// <summary>One unused-unit-in-uses row, as --json writes it.</summary>
  TUxRow = record
    FileName : string;
    Message  : string;
    Certainty: string;
  end;

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= string.Join(CRLF, pLines) + CRLF;
end;

/// <summary>pPath with every backslash doubled, for a JSON string literal.</summary>
function Js(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

/// <summary>The unused-unit-in-uses rows of a lint --json document (a bare array); pOk False when it does not parse.</summary>
function ParseRows(const pJson: string; out pOk: Boolean): TArray<TUxRow>;
begin
  Result:= nil;
  pOk:= False;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if not Assigned(V) then Exit;
  try
    if V is TJSONArray then
    begin
      pOk:= True;
      for var E: TJSONValue in TJSONArray(V) do
      begin
        if (E is TJSONObject) and SameStr(TJSONObject(E).GetValue<string>('rule', ''), RULE_UU) then
        begin
          var R: TUxRow:= Default(TUxRow);
          R.FileName := TPath.GetFileName(TJSONObject(E).GetValue<string>('file_path', ''));
          R.Message  := TJSONObject(E).GetValue<string>('message', '');
          R.Certainty:= TJSONObject(E).GetValue<string>('certainty', '');
          Result:= Result + [R];
        end;
      end;
    end;
  finally
    V.Free;
  end;
end;

/// <summary>The host row whose message quotes unit pUnit; pFound False when there is none.</summary>
function RowOf(const pRows: TArray<TUxRow>; const pUnit: string; out pFound: Boolean): TUxRow;
begin
  Result:= Default(TUxRow);
  pFound:= False;
  for var R: TUxRow in pRows do
  begin
    if SameText(R.FileName, HOST) and R.Message.Contains('''' + pUnit + '''') then
    begin
      pFound:= True;
      Exit(R);
    end;
  end;
end;

/// <summary>True when the host row for pUnit exists, is 'possible' and names shared-unit.</summary>
function IsSharedPossible(const pRows: TArray<TUxRow>; const pUnit: string): Boolean;
var
  Found: Boolean;
begin
  var R: TUxRow:= RowOf(pRows, pUnit, Found);
  Result:= Found and SameStr(R.Certainty, 'possible') and R.Message.Contains(SHARED_CODE + ':');
end;

/// <summary>Writes the manifest pName listing the sections pSections (AppA / AppB) of the fixture tree.</summary>
procedure PutManifest(pFx: TC4Fx; const pName: string; const pSections: array of string);
begin
  var Lines: TArray<string>:= ['{', '  "isolated": true,', '  "indexes": {', '    "outDir": "' + Js(pFx.P('xp')) + '",',
    '    "sections": ['];
  for var I: Integer:= 0 to High(pSections) do
  begin
    var Sep: string:= if I < High(pSections) then ',' else '';
    Lines:= Lines + ['      { "name": "' + pSections[I] + '", "include": ["' +
      Js(pFx.P('xp\' + LowerCase(pSections[I]) + '\' + pSections[I] + '.dproj')) + '"] }' + Sep];
  end;
  pFx.Put('xp\' + pName, Src(Lines + ['    ]', '  }', '}']));
end;

/// <summary>A unit with one export and a registration call in its initialization.</summary>
function RegUnit(const pName, pClass: string): string;
begin
  Result:= Src(['unit ' + pName + ';', '', 'interface', '', 'procedure ' + pName + 'Export;', '', 'implementation', '',
    'uses', '  uSinkX;', '', 'procedure ' + pName + 'Export;', 'begin', 'end;', '', 'initialization',
    '  RegisterClass(''' + pClass + ''');', '', 'end.']);
end;

/// <summary>The .dproj of consumer pApp: main source pApp.dpr, search path ..\lib and ..\common.</summary>
function AppDproj(const pApp: string): string;
begin
  Result:= Src(['<Project><PropertyGroup><ProjectVersion>18.8</ProjectVersion>' +
    '<DCC_UnitSearchPath>..\lib;..\common</DCC_UnitSearchPath><MainSource>' + pApp + '.dpr</MainSource>' +
    '</PropertyGroup></Project>']);
end;

/// <summary>A consumer program pApp that names the shared host and its own user unit.</summary>
function AppDpr(const pApp: string): string;
begin
  Result:= Src(['program ' + pApp + ';', '', 'uses', '  uShHost in ''..\common\uShHost.pas'',',
    '  uUsers' + pApp + ' in ''uUsers' + pApp + '.pas'';', '', 'begin', 'end.']);
end;

procedure TDLTV250unusedxproj25CrossProjectTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250unusedxproj25');
  try
    Fx.Put('xp\lib\uSinkX.pas', Src(['unit uSinkX;', '', 'interface', '', 'procedure RegisterClass(const pName: string);',
      '', 'implementation', '', 'procedure RegisterClass(const pName: string);', 'begin', 'end;', '', 'end.']));
    Fx.Put('xp\lib\uRegBoth.pas', RegUnit('uRegBoth', 'TBoth'));
    Fx.Put('xp\lib\uRegOne.pas', RegUnit('uRegOne', 'TOne'));
    { the shared host: both entries unused here }
    Fx.Put('xp\common\uShHost.pas', Src(['unit uShHost;', '', 'interface', '', 'uses', '  uRegBoth,', '  uRegOne;', '',
      'procedure ShHostRun;', '', 'implementation', '', 'procedure ShHostRun;', 'begin', 'end;', '', 'end.']));
    { AppA links uRegBoth and uRegOne through uUsersAppA; AppB links only uRegBoth through uUsersAppB }
    Fx.Put('xp\appa\AppA.dpr', AppDpr('AppA'));
    Fx.Put('xp\appa\AppA.dproj', AppDproj('AppA'));
    Fx.Put('xp\appa\uUsersAppA.pas', Src(['unit uUsersAppA;', '', 'interface', '', 'procedure UsersARun;', '',
      'implementation', '', 'uses', '  uRegBoth, uRegOne;', '', 'procedure UsersARun;', 'begin', '  uRegBothExport;',
      '  uRegOneExport;', 'end;', '', 'end.']));
    Fx.Put('xp\appb\AppB.dpr', AppDpr('AppB'));
    Fx.Put('xp\appb\AppB.dproj', AppDproj('AppB'));
    Fx.Put('xp\appb\uUsersAppB.pas', Src(['unit uUsersAppB;', '', 'interface', '', 'procedure UsersBRun;', '',
      'implementation', '', 'uses', '  uRegBoth;', '', 'procedure UsersBRun;', 'begin', '  uRegBothExport;', 'end;', '',
      'end.']));
    PutManifest(Fx, 'two.json', ['AppA', 'AppB']);
    PutManifest(Fx, 'one.json', ['AppA']);
    var Two: string:= Fx.P('xp\two.json');
    var IdxA: TDLProcResult:= TT3.Go(Fx, ['index', '--all', '--only', 'AppA', '--config', Two]);
    var IdxB: TDLProcResult:= TT3.Go(Fx, ['index', '--all', '--only', 'AppB', '--config', Two]);
    var DbA: string:= Fx.P('xp\appa\_D-RAG\AppA.sqlite');
    FRec.Add('indexed_both', (IdxA.ExitCode = 0) and (IdxB.ExitCode = 0) and TFile.Exists(DbA) and
      TFile.Exists(Fx.P('xp\appb\_D-RAG\AppB.sqlite')), IdxA.StdOut + IdxA.StdErr + IdxB.StdOut + IdxB.StdErr);

    var OkTwo, OkOne, Found: Boolean;
    var RowsTwo: TArray<TUxRow>:= ParseRows(TT3.Go(Fx, ['lint-all', '--db', DbA, '--config', Two, '--rule', RULE_UU,
      '--json']).StdOut, OkTwo);
    var RowsOne: TArray<TUxRow>:= ParseRows(TT3.Go(Fx, ['lint-all', '--db', DbA, '--config', Fx.P('xp\one.json'),
      '--rule', RULE_UU, '--json']).StdOut, OkOne);
    FRec.Add('json_parsed', OkTwo and OkOne and (Length(RowsTwo) >= 2) and (Length(RowsOne) >= 2),
      Format('two=%d one=%d', [Length(RowsTwo), Length(RowsOne)]));
    var Both: TUxRow:= RowOf(RowsTwo, 'uRegBoth', Found);
    FRec.Add('two_both_linked_certain', Found and SameStr(Both.Certainty, 'certain') and
      not Both.Message.Contains('POSSIBLE'), Both.Certainty + ' ' + Both.Message);
    FRec.Add('two_both_linked_names_projects', Found and ContainsText(Both.Message, 'AppB'), Both.Message);
    var One: TUxRow:= RowOf(RowsTwo, 'uRegOne', Found);
    FRec.Add('two_one_drops_possible', IsSharedPossible(RowsTwo, 'uRegOne') and ContainsText(One.Message, 'AppB links it only through this unit'),
      One.Message);
    FRec.Add('single_linked_possible', IsSharedPossible(RowsOne, 'uRegBoth'), RowOf(RowsOne, 'uRegBoth', Found).Message);
    FRec.Add('single_drops_possible', IsSharedPossible(RowsOne, 'uRegOne'), RowOf(RowsOne, 'uRegOne', Found).Message);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250unusedxproj25CrossProjectTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250unusedxproj25CrossProjectTest.V250unusedxproj25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250unusedxproj25Check', IDS);
  TDUnitX.RegisterTestFixture(TDLTV250unusedxproj25CrossProjectTest);

end.
