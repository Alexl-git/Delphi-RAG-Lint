unit DLT.V314datasvc.Units;

/// <summary>2.14 lane DATASVC314: which units the generated ones need, and what the compiler says about them.</summary>
/// <remarks>Category v314datasvc.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>IThreadStorage stands in the server folder; a project that has it in IuMicObject keeps it there.</summary>
  [TestFixture]
  [Category('v314datasvc')]
  TDLV314Units = class
  strict private
    FRig: TOrmRig;
    procedure RowClasses(const pBeginEnd: string = 'off');
    function Services(const pMore: TArray<string>): string;
    function CompilerText(pBits: Integer; const pProgram, pUnits: string): string;
    procedure OldUnits(const pNames: TArray<string>);
  public
    /// <summary>A repository of rows.sql.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A client with the row classes compiles no unit of FireDAC; with IuMicObject of 2.13 it does (control).</summary>
    [Test] procedure ClientHasNoFireDAC;
    /// <summary>The base class of the pipe clients has the unused thread storage only beside an IuMicObject of 2.13.</summary>
    [Test] procedure PipeClientHasNoFireDAC;
    /// <summary>Without --client-dir gen-dataservice writes the server units and their registration, and says so. A client folder that does not
    /// exist, or --new-key-reply without one, is still refused.</summary>
    [Test] procedure ServerFolderIsEnough;
    /// <summary>The compiler has no hint and no warning for the server units, on either platform.</summary>
    [Test] procedure ServerHasNoHint;
    /// <summary>A project with units of 2.13 gets the missing ones in their form: services, storage and next number compile together.</summary>
    /// <param name="pKept">The units of 2.13 it has, separated by commas.</param>
    [TestCase('Object unit only', 'IuMicObject', '|')]
    [TestCase('Object and storage', 'IuMicObject,uMicThreadStorage', '|')]
    [TestCase('Object, storage and base', 'IuMicObject,uMicThreadStorage,uMicServerDataService', '|')]
    procedure OldProjectCompiles(const pKept: string);
    /// <summary>A storage unit of 2.13 beside a new IuMicObject does not compile: the run names it and says what to do.</summary>
    [Test] procedure OldStorageIsNamed;
    /// <summary>The server units have no finding of any rule but those that hold for each base unit.</summary>
    [Test] procedure ListUnitIsClean;
    /// <summary>2.15: update-orm --list-delete gives services that are written already List and Delete; the program that calls them
    /// compiles and runs, and a second run changes nothing.</summary>
    [Test] procedure UpdateOrmAddsListDelete;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.RegularExpressions, DLT.Compiler, DLT.Process, DLT.T3s1.Common, DLT.T3s5b.Common, DLT.V270ormbin27.Common,
  DLT.V314datasvc.Rows;

const
  REPO = 'u.dlrepo';
  UNITS = 'orm';
  SHARED = 'shared';
  SCRIPT = 'rows.sql';
  COMPILE_TIMEOUT_MS = 300000;
  LINES_OF_STORAGE = 19;
  LINT_TIMEOUT_MS = 600000;

procedure TDLV314Units.Setup;
begin
  FRig:= TOrmRig.Create('v314units', FIXTURE_314);
  FRig.NewRepository(REPO, SCRIPT);
  TDirectory.CreateDirectory(FRig.Fx.P(SHARED));
  TDirectory.CreateDirectory(FRig.Fx.P(UNITS));
end;

procedure TDLV314Units.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV314Units.RowClasses(const pBeginEnd: string);
begin
  FRig.Verb(REPO, ['gen-orm', '--code-dir', FRig.Fx.P(SHARED), '--base-units', 'on', '--begin-end', pBeginEnd, '--save', '--no-manifest', '--no-backup',
    '--apply']);
end;

function TDLV314Units.Services(const pMore: TArray<string>): string;
begin
  var Common: TArray<string>:= ['gen-dataservice', '--code-dir', FRig.Fx.P(SHARED), '--server-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup',
    '--apply'];
  Result:= FRig.Verb(REPO, Common + pMore).Both;
end;

procedure TDLV314Units.OldUnits(const pNames: TArray<string>);
begin
  for var Name: string in pNames do
    FRig.Fx.Put((if Name = 'IuMicObject' then SHARED else UNITS) + '\' + Name + '.PAS', FRig.Fx.Text(Name + '-213.pas'));
end;

function TDLV314Units.CompilerText(pBits: Integer; const pProgram, pUnits: string): string;
begin
  TDirectory.CreateDirectory(FRig.Fx.P('hints'));
  var R: TDLProcResult:= TDLProcess.Run(Format('%sdcc%d.exe', [STUDIO_BIN64, pBits]), ['-Q', '-B', '-CC', '-H+', '-W+', '-GD',
    '-NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml', '-U' + pUnits, '-NU' + FRig.Fx.P('hints'), '-E' + FRig.Fx.P('hints'), pProgram + '.dpr'],
    FRig.Fx.Work, COMPILE_TIMEOUT_MS);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, SHOWN_LEN));
  Result:= R.Both;
end;

procedure TDLV314Units.ClientHasNoFireDAC;

  { the segments of the map file name every unit of the program }
  function HasFireDAC: Boolean;
  begin
    CompilerText(WIN64_BITS, 'Client', FRig.Fx.P(SHARED));
    var Map: string:= TFile.ReadAllText(FRig.Fx.P('hints\Client.map'));
    Assert.Contains(Map, 'uCUSTOMER', 'the map names the units');
    Result:= Map.Contains('M=FireDAC.');
  end;

begin
  RowClasses;
  Assert.IsFalse(HasFireDAC);
  OldUnits(['IuMicObject']);
  Assert.IsTrue(HasFireDAC, 'control');
end;

procedure TDLV314Units.PipeClientHasNoFireDAC;
const
  BASE = 'cli\uMicClientDataService.PAS';

  function BaseText: string;
  begin
    if TFile.Exists(FRig.Fx.P(BASE)) then
      TFile.Delete(FRig.Fx.P(BASE));
    Services(['--base-units', 'off', '--client-dir', FRig.Fx.P('cli')]);
    Result:= FRig.Fx.Text(BASE);
  end;

begin
  RowClasses;
  TDirectory.CreateDirectory(FRig.Fx.P('cli'));
  var Text: string:= BaseText;
  Assert.IsFalse(TRegEx.IsMatch(Text, '(?i)ThreadStorage|FireDAC'), TRegEx.Match(Text, '(?i).*(?:ThreadStorage|FireDAC).*').Value);
  { nothing else is missing: with the storage taken out by hand the old text is the same }
  OldUnits(['IuMicObject']);
  var Old: string:= BaseText;
  Assert.Contains(Old, 'property ThreadStorage: IThreadStorage read GetThreadStorage write SetThreadStorage;', 'control');
  var OldCount: Integer:= Length(Old.Split([#13#10]));
  Assert.AreEqual<Integer>(OldCount - LINES_OF_STORAGE, Length(Text.Split([#13#10])));
  Assert.Contains(Text, '    constructor Create(pConnection: TPipeClientConnection; const pTableId: string; const pLogger: IABZLoggingSys);'#13#10 +
    '    /// <summary>Loads the row');
  Assert.Contains(Text, 'end;'#13#10#13#10'function TMicClientDataService<I>.Load(');
end;

procedure TDLV314Units.ServerFolderIsEnough;
const
  NOTE = 'no --client-dir: only the server units are written';
begin
  RowClasses;
  var Server: TArray<string>:= ['gen-dataservice', '--code-dir', FRig.Fx.P(SHARED), '--server-dir', FRig.Fx.P(UNITS), '--base-units', 'off', '--no-manifest',
    '--no-backup', '--apply'];
  Assert.Contains(FRig.Verb(REPO, Server + ['--client-dir', FRig.Fx.P('none')], 1).Both, 'give --client-dir');
  Assert.Contains(FRig.Verb(REPO, Server + ['--new-key-reply'], 1).Both, 'give --client-dir');
  Assert.IsTrue(TDirectory.IsEmpty(FRig.Fx.P(UNITS)), 'a refused run writes nothing');
  Assert.Contains(FRig.Verb(REPO, Server).Both, NOTE);
  for var Name: string in ['uCUSTOMER_SERVER', 'uDIContainerConfig', 'uMicServerDataService'] do
    Assert.IsTrue(TFile.Exists(FRig.Fx.P(UNITS + '\' + Name + '.PAS')), Name);
  Assert.AreEqual<Integer>(0, Length(TDirectory.GetFiles(FRig.Fx.Work, '*client*.pas', TSearchOption.soAllDirectories)), 'no client unit');
  { control: both folders, and the server units are the same }
  var Old: string:= FRig.Fx.Text(UNITS + '\uDIContainerConfig.PAS');
  TDirectory.CreateDirectory(FRig.Fx.P('cli'));
  Assert.DoesNotContain(FRig.Verb(REPO, Server + ['--client-dir', FRig.Fx.P('cli')]).Both, NOTE);
  Assert.IsTrue(TFile.Exists(FRig.Fx.P('cli\uCUSTOMER_CLIENT.PAS')));
  Assert.AreEqual(Old, FRig.Fx.Text(UNITS + '\uDIContainerConfig.PAS'));
end;

procedure TDLV314Units.ServerHasNoHint;
begin
  RowClasses;
  Services(['--list-delete']);
  for var Bits: Integer in [WIN64_BITS, WIN32_BITS] do
  begin
    var Said: string:= '';
    for var M: TMatch in TRegEx.Matches(CompilerText(Bits, 'ListDelete', FRig.Fx.P(SHARED) + ';' + FRig.Fx.P(UNITS)), '(?m)^.*\b[HW]\d{4}\b.*$') do
      Said:= Said + M.Value.Trim + ' | ';
    Assert.AreEqual('', Said);
  end;
end;

procedure TDLV314Units.OldProjectCompiles(const pKept: string);
begin
  OldUnits(pKept.Split([',']));
  RowClasses;
  Services(['--list-delete']);
  Assert.AreEqual(FRig.Fx.Text('IuMicObject-213.pas'), FRig.Fx.Text(SHARED + '\IuMicObject.PAS'));
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'ListDelete', FRig.Fx.P(SHARED) + ';' + FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', 'ListDelete', SCRIPT), 'ALL OK');
end;

procedure TDLV314Units.OldStorageIsNamed;
begin
  RowClasses;
  OldUnits(['uMicThreadStorage']);
  var Output: string:= Services([]);
  Assert.IsTrue(TRegEx.IsMatch(Output, 'uMicThreadStorage\.PAS: WARNING, .*delete it and run gen-dataservice again'), Copy(Output, 1, SHOWN_LEN));
end;

procedure TDLV314Units.ListUnitIsClean;
const
  { the units this lane writes or changes; v311orm judges the others, with a table that uses every routine of theirs }
  JUDGED = '(?i)^(?:uMicServerListService|uMicServerDataService|uMicThreadStorage|u\w+_SERVER)\.pas$';
  { those of KEPT_RULES of v311orm }
  KEPT = '^(?:own-class-member-count|speculative-generality|repeated-string-literal|rule-skipped-error) ';
begin
  RowClasses('on');
  Services(['--list-delete', '--begin-end', 'on']);
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(FRig.Fx, ['rules', '--json']).StdOut);
  var Ids: TArray<string>:= nil;
  try
    for var Rule: TJSONValue in Json.GetValue<TJSONArray>('rules') do
      Ids:= Ids + [Rule.GetValue<string>('id')];
  finally
    Json.Free;
  end;
  { the program of the run test, with the units it uses listed }
  var Lines: TArray<string>:= nil;
  for var Folder: string in [SHARED, UNITS] do
    for var FileName: string in TDirectory.GetFiles(FRig.Fx.P(Folder), '*.pas') do
      Lines:= Lines + [Format('  %s in ''%s\%s''', [TPath.GetFileNameWithoutExtension(FileName), Folder, TPath.GetFileName(FileName)])];
  var Text: string:= FRig.Fx.Text('ListDelete.dpr');
  FRig.Fx.Put('ListDelete.dpr', TRegEx.Replace(Text, '(?s)  IuMicObject, iLogging.*?;', string.Join(','#13#10, Lines).Replace('$', '$$') + ';'));
  Assert.IsTrue(TT3s5bLib.Available, 'environment: no library index');
  var Db: string:= FRig.Fx.P('l.sqlite');
  var R: TDLProcResult:= TT3.Go(FRig.Fx, ['index', '--project', FRig.Fx.P('ListDelete.dpr'), '--db', Db, '--library-db', TT3s5bLib.Path]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, SHOWN_LEN));
  R:= TT3.Go(FRig.Fx, ['lint-all', '--db', Db, '--library-db', TT3s5bLib.Path, '--enable', string.Join(',', Ids), '--json'], False, LINT_TIMEOUT_MS);
  Json:= TJSONObject.ParseJSONValue(R.StdOut);
  var Left: string:= '';
  try
    Assert.IsTrue(Json is TJSONArray, Copy(R.Both, 1, SHOWN_LEN));
    for var Item: TJSONValue in TJSONArray(Json) do
    begin
      var Where: string:= TPath.GetFileName(Item.GetValue<string>('file_path'));
      var Finding: string:= Format('%s %s:%d %s', [Item.GetValue<string>('rule'), Where, Item.GetValue<Integer>('start_line'), Item.GetValue<string>('message')]);
      if TRegEx.IsMatch(Where, JUDGED) and not TRegEx.IsMatch(Finding, KEPT) then
        Left:= Left + Finding + sLineBreak;
    end;
  finally
    Json.Free;
  end;
  Assert.AreEqual('', Copy(Left, 1, SHOWN_LEN));
end;

procedure TDLV314Units.UpdateOrmAddsListDelete;
begin
  RowClasses;
  Services([]);
  Assert.DoesNotContain(FRig.Fx.Text(UNITS + '\uCUSTOMER_SERVER.PAS'), 'TMicServerListService', 'control');
  var Update: TArray<string>:= ['update-orm', '--code-dir', FRig.Fx.P(SHARED), '--server-dir', FRig.Fx.P(UNITS), '--list-delete', '--no-manifest',
    '--no-backup', '--apply'];
  FRig.Verb(REPO, Update);
  var Once: string:= FRig.Fx.Text(UNITS + '\uCUSTOMER_SERVER.PAS');
  Assert.Contains(Once, 'class(TMicServerListService<ImcCUSTOMER>');
  Assert.Contains(Once, 'function NewRow: ImcCUSTOMER; override;');
  FRig.Verb(REPO, Update);
  Assert.AreEqual(Once, FRig.Fx.Text(UNITS + '\uCUSTOMER_SERVER.PAS'), 'a second run');
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'ListDelete', FRig.Fx.P(SHARED) + ';' + FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', 'ListDelete', SCRIPT), 'ALL OK');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314Units);

end.