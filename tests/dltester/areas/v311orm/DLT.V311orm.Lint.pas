unit DLT.V311orm.Lint;

/// <summary>2.11 lane ORM311: generated units have no finding of any rule, the rules that are off by default included.</summary>
/// <remarks>The library index is only read. Category v311orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>All rules over two artificial schemas and a program that uses every service.</summary>
  [TestFixture]
  [Category('v311orm')]
  TDLV311OrmLint = class
  strict private
    FRig: TOrmRig;
    function AllRules: string;
    function Findings(const pProject, pRules, pLibrary: string): TArray<string>;
    function LibraryFile: string;
    procedure WriteProgram(const pName, pDir: string);
  public
    /// <summary>The rules that remain are those of KEPT_RULES, each for a reason of the schema.</summary>
    [Test] procedure NoFindingOfAnyRule;
    /// <summary>Without --begin-end the units have no finding of a rule that is on by default; with it redundant-begin-end is there.</summary>
    [Test] procedure NoFindingOfDefaultRules;
    /// <summary>A property named by a reserved word, `&Begin`, belongs to its accessor GetBegin: neither its name nor its documentation is
    /// reported. A property with another accessor, and one without documentation, are.</summary>
    [Test] procedure ReservedWordAsPropertyName;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.RegularExpressions, DLT.Process, DLT.T3s1.Common;

const
  REPO = 'l.dlrepo';
  UNITS = 'orm';
  LINT_TIMEOUT_MS = 600000;
  LIBRARY_FALLBACK = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';
  { a row class has the members its table has columns; IThreadStorage is there for the program that has storages of its own; the texts of
    two SQL statements for two tables are equal by chance and change apart; a rule the project has no settings for }
  KEPT_RULES: array [0 .. 3] of string = ('own-class-member-count', 'speculative-generality', 'repeated-string-literal', 'rule-skipped-error');

{ the ids of all rules, comma separated }
function TDLV311OrmLint.AllRules: string;
begin
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(FRig.Fx, ['rules', '--json']).StdOut);
  try
    var Ids: TArray<string>:= nil;
    for var Rule: TJSONValue in Json.GetValue<TJSONArray>('rules') do
      Ids:= Ids + [Rule.GetValue<string>('id')];
    Assert.IsTrue(Length(Ids) > 500, 'rules --json');
    Result:= string.Join(',', Ids);
  finally
    Json.Free;
  end;
end;

{ a program that saves a row of every table }
procedure TDLV311OrmLint.WriteProgram(const pName, pDir: string);
begin
  var Units: TArray<string>:= nil;
  var Calls: string:= '';
  for var FileName: string in TDirectory.GetFiles(FRig.Fx.P(pDir), '*.pas') do
  begin
    var Name: string:= TPath.GetFileNameWithoutExtension(FileName);
    if SameText(Name, 'uMicOrmRegister') then
      Continue;
    Units:= Units + [Format('  %s in ''%s\%s''', [Name, pDir, TPath.GetFileName(FileName)])];
    if Name.EndsWith('_SERVER') then
      Calls:= Calls + Format('  Work<Imc%0:s>(TDataService_%0:s_SERVER.Create(Storage, Log), Tmc%0:s.Create(nil));'#13#10,
        [Name.Substring(1, Name.Length - Length('u_SERVER'))]);
  end;
  FRig.Fx.Put(pName + '.dpr', Format('program %s;'#13#10#13#10'uses'#13#10'%s;'#13#10#13#10'var'#13#10'  Storage: IThreadStorage;'#13#10 +
    '  Log: IABZLoggingSys;'#13#10#13#10'begin'#13#10 +
    '  Storage:= TMicThreadStorage.Create(nil);'#13#10'  Log:= TLastErrorLog.Create;'#13#10'%send.'#13#10, [pName, string.Join(','#13#10, Units), Calls]));
end;

{ the platform library, read only }
function TDLV311OrmLint.LibraryFile: string;
begin
  Result:= '';
  for var Line: string in TT3.Go(FRig.Fx, ['resolve-dbs', '--platform', 'Win64']).StdOut.Split([#10]) do
    if TFile.Exists(Line.Trim) then
      Result:= Line.Trim;
  { an engine copy with a drag-lint.json of its own lists none }
  if (Result = '') and TFile.Exists(LIBRARY_FALLBACK) then
    Result:= LIBRARY_FALLBACK;
  Assert.AreNotEqual('', Result, 'environment: no library index');
end;

{ rule, file and line of every finding outside the program }
function TDLV311OrmLint.Findings(const pProject, pRules, pLibrary: string): TArray<string>;
begin
  Result:= nil;
  var Db: string:= FRig.Fx.P(pProject + '.sqlite');
  var R: TDLProcResult:= TT3.Go(FRig.Fx, ['index', '--project', FRig.Fx.P(pProject + '.dpr'), '--db', Db, '--library-db', pLibrary]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, SHOWN_LEN));
  R:= TT3.Go(FRig.Fx, ['lint-all', '--db', Db, '--library-db', pLibrary, '--enable', pRules, '--json'], False, LINT_TIMEOUT_MS);
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(Json is TJSONArray, Copy(R.Both, 1, SHOWN_LEN));
    for var Item: TJSONValue in TJSONArray(Json) do
      if not SameText(TPath.GetExtension(Item.GetValue<string>('file_path')), '.dpr') and
        not SameText(TPath.GetExtension(Item.GetValue<string>('file_path')), '.sql') then
        Result:= Result + [Format('%s %s:%d', [Item.GetValue<string>('rule'), TPath.GetFileName(Item.GetValue<string>('file_path')),
          Item.GetValue<Integer>('start_line')])];
  finally
    Json.Free;
  end;
end;

procedure TDLV311OrmLint.NoFindingOfAnyRule;
begin
  FRig:= TOrmRig.Create('v311lint');
  try
    FRig.Fx.Put('all.sql', FRig.Fx.Text('borders.sql') + FRig.Fx.Text('names.sql'));
    FRig.NewRepository(REPO, 'all.sql');
    { missing-begin-end is one of the rules }
    FRig.Generate(REPO, UNITS, 'on');
    WriteProgram('Clean', UNITS);
    var Left: TArray<string>:= nil;
    for var Finding: string in Findings('Clean', AllRules, LibraryFile) do
      if not TRegEx.IsMatch(Finding, '^(?:' + string.Join('|', KEPT_RULES) + ') ') then
        Left:= Left + [Finding];
    Assert.AreEqual('', string.Join(' ; ', Left));
    { control: one body without begin .. end in a generated unit is found }
    var FileName: string:= UNITS + '\uMicFieldHelpers.PAS';
    FRig.Fx.Put(FileName, FRig.Fx.Text(FileName).Replace('end.', 'procedure Control(var pValue: Integer);'#13#10'begin'#13#10'  if pValue > 0 then'#13#10 +
      '    pValue:= 0;'#13#10'end;'#13#10#13#10'end.'));
    Assert.Contains(string.Join(' ; ', Findings('Clean', AllRules, LibraryFile)), 'missing-begin-end uMicFieldHelpers.PAS');
  finally
    FreeAndNil(FRig);
  end;
end;

procedure TDLV311OrmLint.NoFindingOfDefaultRules;
const
  { off by default since 2.11, on with --profile style; Findings enables it }
  DEFAULT_RULE = 'redundant-begin-end';
begin
  FRig:= TOrmRig.Create('v311lintoff');
  try
    FRig.Fx.Put('all.sql', FRig.Fx.Text('borders.sql') + FRig.Fx.Text('names.sql'));
    FRig.NewRepository(REPO, 'all.sql');
    FRig.Generate(REPO, UNITS);
    WriteProgram('Plain', UNITS);
    Assert.AreEqual('', string.Join(' ; ', Findings('Plain', DEFAULT_RULE, LibraryFile)));
    FRig.Generate(REPO, 'bracketed', 'on');
    WriteProgram('Control', 'bracketed');
    Assert.Contains(string.Join(' ; ', Findings('Control', DEFAULT_RULE, LibraryFile)), DEFAULT_RULE, 'control');
  finally
    FreeAndNil(FRig);
  end;
end;

procedure TDLV311OrmLint.ReservedWordAsPropertyName;
begin
  FRig:= TOrmRig.Create('v311amp');
  try
    FRig.Fx.Put('uWords.pas', string.Join(#13#10, ['unit uWords;', '', 'interface', '', 'type', '  /// <summary>Words.</summary>', '  TWords = class',
      '  private', '    FBegin: Integer;', '    FEnd: Integer;', '  public', '    function GetBegin: Integer;', '    function GetOther: Integer;',
      '    /// <summary>The start.</summary>', '    property &Begin: Integer read GetBegin;', '    /// <summary>The stop.</summary>',
      '    property &End: Integer read GetOther;', '    function GetType: Integer;', '    property &Type: Integer read GetType;', '  end;', '',
      'implementation', '', 'function TWords.GetBegin: Integer;', 'begin', '  Result:= FBegin;', 'end;', '', 'function TWords.GetOther: Integer;',
      'begin', '  Result:= FEnd;', 'end;', '', 'function TWords.GetType: Integer;', 'begin', '  Result:= FEnd;', 'end;', '', 'end.', '']));
    FRig.Fx.Put('Words.dpr', 'program Words;'#13#10'uses'#13#10'  uWords in ''uWords.pas'';'#13#10'begin'#13#10'end.'#13#10);
    var Found: string:= string.Join(' ; ', Findings('Words', 'property-accessor-name,missing-doc', 'none')) + ' ;';
    Assert.DoesNotContain(Found, 'property-accessor-name uWords.pas:15 ', '&Begin read GetBegin');
    Assert.Contains(Found, 'property-accessor-name uWords.pas:17 ', 'control: &End read GetOther');
    Assert.DoesNotContain(Found, 'missing-doc uWords.pas:12 ', 'GetBegin has the documentation of &Begin');
    Assert.Contains(Found, 'missing-doc uWords.pas:19 ', 'control: &Type has none');
  finally
    FreeAndNil(FRig);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311OrmLint);

end.
