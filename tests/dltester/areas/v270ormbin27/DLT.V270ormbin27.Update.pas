unit DLT.V270ormbin27.Update;

/// <summary>2.7 lane ORMBIN27: --stream-form takes the MStreams form out of existing units (update-orm) and new ones, and names what
/// hand code keeps.</summary>
/// <remarks>Category v270ormbin27. The units come from fixture\old.sql; each test changes the text of its own copy.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.V260ormbind26.Common;

type
  /// <summary>update-orm and the generator verbs with --stream-form and --base-units.</summary>
  [TestFixture]
  [Category('v270ormbin27')]
  TDLV270OrmBinUpdate = class
  strict private
    FRig: TBindRig;
    FSetupError: string;
    procedure Make(const pDir: string);
    function Run(const pDir: string; const pExtra: TArray<string>): TDLProcResult;
    procedure Edit(const pFile, pOld, pNew: string);
    procedure KeptWith(const pDir, pOld, pNew, pNamed: string);
  public
    /// <summary>Seeds the repository.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Without the option new units have the binary form only, the same text as with --stream-form binary (2.10; both forms
    /// before). Control: --stream-form both still writes both.</summary>
    [Test] procedure DefaultIsBinary;
    /// <summary>An updated project equals one generated in the binary form; no unit names MStreams; a second run changes nothing.</summary>
    [Test] procedure UpdateEqualsNew;
    /// <summary>With an index that knows MStreams the unit goes too, although it declares the names that moved to uMicFieldHelpers; a
    /// name only MStreams has keeps it in the unit that uses it.</summary>
    [Test] procedure WithAnIndex;
    /// <summary>--stream-form services changes the client and server units and leaves the row classes.</summary>
    [Test] procedure ServicesOnly;
    /// <summary>A hand line in region 10: both methods stay byte for byte, the exit code is 4, one line names file, line and text;
    /// --overwrite-edited 10 removes them.</summary>
    [Test] procedure HandLineInRegion;
    /// <summary>The same for hand code behind region 11, in front of region 10, a variable, a comment above the method and hand-written
    /// documentation.</summary>
    [Test] procedure HandCodeBesideRegion;
    /// <summary>Hand code in the stream lines of the client base unit: the unit keeps them and is named.</summary>
    [Test] procedure HandCodeInClient;
    /// <summary>Another unit that calls Writer of a generated class is named with file and line.</summary>
    [Test] procedure CallersAreNamed;
    /// <summary>--save stores the form for later runs, both as well as binary.</summary>
    [Test] procedure SettingIsSaved;
    /// <summary>Unknown values and base units with another form than binary are refused, nothing is written.</summary>
    [Test] procedure WrongValuesAreRefused;
    /// <summary>A base class with abstract Writer / Reader, or an IMicObject without WriteTo: the run stops and says what to do.</summary>
    [Test] procedure BaseThatDoesNotFit;
    /// <summary>The client and server units in the binary form compile against a base class with WriteTo / ReadFrom and no Writer /
    /// Reader (the public one with the form parameter of the older base) and the pipe stand-ins of tests\fieldrepo\ormgen.</summary>
    [Test] procedure DataServicesCompile;
    /// <summary>gen-orm-tests writes no MStreams test in the binary form; control: it does otherwise.</summary>
    [Test] procedure TestsWithoutMStreams;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, System.Generics.Collections, DLT.Paths, DLT.T3s1.Common, DLT.T4e.Dcc;

const
  AREA = 'v270ormbin27';
  EXIT_KEPT = 4;
  U_PAS = '\orm\uBIN27.PAS';
  CLIENT_PAS = '\cli\uBIN27_CLIENT.PAS';
  { the client side stream code all tables share }
  BASE_PAS = '\cli\uMicClientDataService.PAS';
  OPT_FORM = '--stream-form';
  BINARY = 'binary';
  PAT_OLD = '(?i)MStreams|TABZMemoryStream|StreamOut|StreamIn\b|uMicStreamFields';
  PAT_OLD_METHODS = '(?i)function (?:TmcBIN27\.)?(?:Writer|Reader)\(';
  BOTH_METHODS = 4;

procedure TDLV270OrmBinUpdate.SetupFixture;
begin
  try
    FRig:= TBindRig.Create('v270ormbinupd', AREA, 'old.sql');
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v270 ORMBIN27: kept in FSetupError, Make asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV270OrmBinUpdate.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

{ the units with both forms in pDir }
procedure TDLV270OrmBinUpdate.Make(const pDir: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FRig.Generate(pDir, [OPT_FORM, 'both']);
end;

function TDLV270OrmBinUpdate.Run(const pDir: string; const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= FRig.Update(pDir, ['--client-dir', FRig.P(pDir + '\cli')] + pExtra);
end;

procedure TDLV270OrmBinUpdate.Edit(const pFile, pOld, pNew: string);
begin
  var Text: string:= FRig.Text(pFile);
  Assert.IsTrue(Text.Contains(pOld), pFile + ' has no: ' + pOld);
  TFile.WriteAllText(FRig.P(pFile), StringReplace(Text, pOld, pNew, []), TEncoding.ASCII);
end;

function Methods(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, PAT_OLD_METHODS).Count;
end;

procedure TDLV270OrmBinUpdate.DefaultIsBinary;
const
  PAT_GUID = '\{[0-9A-F]{8}-[0-9A-F-]{27}\}';
begin
  Make('both');
  Assert.AreEqual(BOTH_METHODS, Methods(FRig.Text('both' + U_PAS)), 'control');
  Assert.Contains(FRig.Text('both' + BASE_PAS), 'TABZMemoryStream');
  FRig.Generate('named', [OPT_FORM, BINARY]);
  FRig.Generate('plain', []);
  Assert.AreEqual(0, Methods(FRig.Text('plain' + U_PAS)));
  for var FileName: string in TDirectory.GetFiles(FRig.P('plain'), '*.*', TSearchOption.soAllDirectories) do
    Assert.AreEqual(TRegEx.Replace(TFile.ReadAllText(FileName), PAT_GUID, ''),
      TRegEx.Replace(TFile.ReadAllText(FileName.Replace('\plain\', '\named\')), PAT_GUID, ''), False, FileName);
end;

{ the unit without its interface ids and its uses clauses, and the units of those in order: an updated clause keeps its order }
function Comparable(const pFile: string): string;
const
  PAT_USES = '(?is)^uses\s([^;]*);';
begin
  var Text: string:= TRegEx.Replace(TFile.ReadAllText(pFile), '\{[0-9A-F]{8}-[0-9A-F-]{27}\}', '');
  { an emptied clause leaves its blank line }
  Result:= TRegEx.Replace(TRegEx.Replace(Text, PAT_USES, '', [roMultiLine]), '(?:\r\n){2,}', #13#10);
  for var M: TMatch in TRegEx.Matches(Text, PAT_USES, [roMultiLine]) do
  begin
    var Units: TArray<string>:= TRegEx.Split(M.Groups[1].Value.Trim, '\s*,\s*');
    TArray.Sort<string>(Units);
    Result:= Result + string.Join(',', Units) + #13#10;
  end;
end;

procedure TDLV270OrmBinUpdate.UpdateEqualsNew;
begin
  Make('old');
  FRig.Generate('new', [OPT_FORM, BINARY]);
  var R: TDLProcResult:= Run('old', [OPT_FORM, BINARY, '--apply']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  for var FileName: string in TDirectory.GetFiles(FRig.P('new'), '*.PAS', TSearchOption.soAllDirectories) do
  begin
    var Found: TMatch:= TRegEx.Match(TFile.ReadAllText(FileName), PAT_OLD);
    Assert.IsFalse(Found.Success, FileName + ': ' + Found.Value);
    Assert.AreEqual(Comparable(FileName), Comparable(FileName.Replace('\new\', '\old\').Replace('\srv\uMicFieldHelpers', '\orm\uMicFieldHelpers')), False, FileName);
  end;
  Assert.Contains(FRig.Text('new' + BASE_PAS), 'WriteTo(Stream, msfBinary)');
  R:= Run('old', [OPT_FORM, BINARY]);
  Assert.IsTrue(R.Both.Contains('0 new, 0 changed'), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV270OrmBinUpdate.WithAnIndex;
const
  SERVER_PAS = '\srv\uBIN27_SERVER.PAS';
  PAT_LISTED = '(?i)[,\s]MStreams\s*[,;]';
begin
  Make('indexed');
  Assert.IsTrue(TRegEx.IsMatch(FRig.Text('indexed' + SERVER_PAS), PAT_LISTED), 'control');
  Edit('indexed\srv\uBIN27B_SERVER.PAS', '  inherited Create(pThreadStorage, ALog', '  var Mine: TABZMemoryStream:= nil;'#13#10'  inherited Create(pThreadStorage, ALog');
  var Index: string:= FRig.P('stubs.sqlite');
  { 2.11 finds both base units through the index: ready for the binary form }
  TDirectory.Copy(TDLPaths.Repo('tests\fieldrepo\ormgen'), FRig.P('stubs'));
  var Base: string:= FRig.P('stubs\uMicObjectBase.pas');
  TFile.WriteAllText(Base, TFile.ReadAllText(Base).Replace(' virtual; abstract;', ' virtual;'), TEncoding.ASCII);
  Base:= FRig.P('stubs\IuMicObject.pas');
  TFile.WriteAllText(Base, TFile.ReadAllText(Base).Replace('    property Modified:', '    function WriteTo(pTarget: TStream; pFormat: TMicStreamFormat): TMicStreamResult;'#13#10 +
    '    function ReadFrom(pSource: TStream; pFormat: TMicStreamFormat): TMicStreamResult;'#13#10'    property Modified:'), TEncoding.ASCII);
  var R: TDLProcResult:= TT3.Go(FRig.Fx, ['index', FRig.P('stubs'), '--db', Index]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  R:= Run('indexed', [OPT_FORM, BINARY, '--db', Index, '--apply']);
  Assert.IsFalse(TRegEx.IsMatch(FRig.Text('indexed' + SERVER_PAS), PAT_LISTED), Copy(R.Both, 1, MSG_LEN));
  Assert.Contains(FRig.Text('indexed' + SERVER_PAS), 'uMicFieldHelpers');
  Assert.IsTrue(TRegEx.IsMatch(FRig.Text('indexed\srv\uBIN27B_SERVER.PAS'), PAT_LISTED), 'still used');
end;

procedure TDLV270OrmBinUpdate.ServicesOnly;
begin
  Make('srvonly');
  var Before: string:= FRig.Text('srvonly' + U_PAS);
  var R: TDLProcResult:= Run('srvonly', [OPT_FORM, 'services', '--apply']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(Before, FRig.Text('srvonly' + U_PAS), False);
  for var Name: string in [CLIENT_PAS, '\srv\uBIN27_SERVER.PAS', BASE_PAS] do
    Assert.IsFalse(TRegEx.IsMatch(FRig.Text('srvonly' + Name), PAT_OLD), Name);
end;

procedure TDLV270OrmBinUpdate.HandLineInRegion;
const
  HAND = '    if fID = 9 then Beep;'#13#10;
begin
  Make('region');
  var Text: string:= FRig.Text('region' + U_PAS);
  Text:= TRegEx.Replace(Text, '(\{\$REGION ''[\w-]+ 10)[^'']*(''\}\r\n)', '$1$2' + HAND.Replace('$', '$$'));
  TFile.WriteAllText(FRig.P('region' + U_PAS), Text, TEncoding.ASCII);
  var R: TDLProcResult:= Run('region', [OPT_FORM, BINARY, '--apply']);
  Assert.AreEqual(EXIT_KEPT, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(BOTH_METHODS, Methods(FRig.Text('region' + U_PAS)));
  Assert.Contains(FRig.Text('region' + U_PAS), HAND);
  Assert.Contains(R.Both, 'uBIN27.PAS: REFUSED region 10');
  Assert.Contains(R.Both, 'Writer / Reader stay');
  { the other table has no hand code }
  Assert.IsFalse(FRig.Text('region\orm\uBIN27B.PAS').Contains('.Writer('), 'uBIN27B');
  R:= Run('region', [OPT_FORM, BINARY, '--overwrite-edited', '10', '--apply']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(0, Methods(FRig.Text('region' + U_PAS)));
end;

{ pNew in place of pOld in the class unit: the methods and pNew stay, the run names pNamed }
procedure TDLV270OrmBinUpdate.KeptWith(const pDir, pOld, pNew, pNamed: string);
begin
  Make(pDir);
  Edit(pDir + U_PAS, pOld, pNew);
  var R: TDLProcResult:= Run(pDir, [OPT_FORM, BINARY, '--apply']);
  Assert.AreEqual(EXIT_KEPT, R.ExitCode, pDir + ': ' + Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(BOTH_METHODS, Methods(FRig.Text(pDir + U_PAS)), pDir);
  Assert.Contains(FRig.Text(pDir + U_PAS), pNew, pDir);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, 'uBIN27\.PAS: REFUSED [^\r\n]*line \d+[^\r\n]*' + TRegEx.Escape(pNamed)), pDir + ': ' + R.Both);
end;

procedure TDLV270OrmBinUpdate.HandCodeBesideRegion;
const
  WRITER_BODY = 'function TmcBIN27.Writer(AStream: TABZMemoryStream): boolean;';
begin
  Make('shape');
  var Text: string:= FRig.Text('shape' + U_PAS);
  var Writer: string:= TRegEx.Match(Text, '(?im)^function TmcBIN27\.Writer\([^\r\n]*').Value;
  var Reader: string:= TRegEx.Match(Text, '(?is)\{\$ENDREGION ''[\w-]+ 11''\}').Value;
  var Decl: string:= TRegEx.Match(Text, '(?im)^ *function Writer\([^\r\n]*').Value;
  Assert.IsTrue((Writer <> '') and (Reader <> '') and (Decl <> ''), WRITER_BODY);
  var Ahead: string:= TRegEx.Match(Text, '(?is)\bbegin\s+Result\s*:=\s*True;(?=\s*\{\$REGION ''[\w-]+ 10\b)').Value;
  Assert.AreNotEqual('', Ahead, 'the frame of Writer');
  KeptWith('behind', Reader, Reader + #13#10'  fQty9:= 9;', 'fQty9:= 9;');
  KeptWith('front', Ahead, Ahead + #13#10'  Beep;', 'Beep;');
  KeptWith('variable', Writer, Writer + #13#10'var'#13#10'  Mine: string;', 'Mine: string;');
  KeptWith('above', Writer, '{ why this order }'#13#10 + Writer, 'why this order');
  KeptWith('doc', Decl, '    /// <summary>The format of the older clients.</summary>'#13#10 + Decl, 'documentation of Writer');
end;

procedure TDLV270OrmBinUpdate.HandCodeInClient;
begin
  Make('client');
  Edit('client' + BASE_PAS, 'TABZMemoryStream.Create;', 'TABZMemoryStream.Create; pObj.Writer(Stream);');
  var R: TDLProcResult:= Run('client', [OPT_FORM, BINARY, '--apply']);
  Assert.AreEqual(EXIT_KEPT, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.Contains(FRig.Text('client' + BASE_PAS), 'TABZMemoryStream.Create; pObj.Writer(Stream);');
  Assert.IsTrue(TRegEx.IsMatch(R.Both, 'uMicClientDataService\.PAS: REFUSED stream code[^\r\n]*line\(s\) \d+'), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV270OrmBinUpdate.CallersAreNamed;
begin
  Make('callers');
  FRig.Fx.Put('callers\orm\uMine.PAS', 'unit uMine;'#13#10'interface'#13#10'uses uBIN27, MStreams;'#13#10'implementation'#13#10 +
    'procedure Send(const pObj: ImcBIN27; pStream: TABZMemoryStream);'#13#10'begin'#13#10'  pObj.Writer(pStream);'#13#10'end;'#13#10'end.');
  FRig.Fx.Put('callers\orm\uOther.PAS', 'unit uOther;'#13#10'interface'#13#10'implementation'#13#10'begin'#13#10'  X.Writer(1);'#13#10'end.');
  FRig.Fx.Put('callers\orm\uCopy.PAS', 'unit uCopy;'#13#10'interface'#13#10'implementation'#13#10 +
    'function TmcBIN27.Writer(AStream: TABZMemoryStream): boolean;'#13#10'begin'#13#10'end;'#13#10'end.');
  var R: TDLProcResult:= Run('callers', [OPT_FORM, BINARY]);
  Assert.Contains(R.Both, 'uMine.PAS(7): calls pObj.Writer(...)');
  Assert.IsFalse(R.Both.Contains('uOther.PAS'), 'names no generated class');
  Assert.IsFalse(R.Both.Contains('uCopy.PAS'), 'the header of a method is no call');
end;

procedure TDLV270OrmBinUpdate.SettingIsSaved;
begin
  Make('saved');
  var Unset: string:= FRig.P('unset.dlrepo');
  TFile.Copy(FRig.Repo, Unset, True);
  try
    var R: TDLProcResult:= Run('saved', [OPT_FORM, BINARY, '--save', '--apply']);
    Assert.Contains(R.Both, 'repository setting stream_form = binary');
    R:= Run('saved', []);
    Assert.IsTrue(R.Both.Contains('0 new, 0 changed'), Copy(R.Both, 1, MSG_LEN));
    FRig.Generate('saved2', []);
    Assert.AreEqual(0, Methods(FRig.Text('saved2' + U_PAS)));
    R:= Run('saved', [OPT_FORM, 'both', '--save', '--apply']);
    Assert.Contains(R.Both, 'repository setting stream_form = both');
    FRig.Generate('saved3', []);
    Assert.AreEqual(BOTH_METHODS, Methods(FRig.Text('saved3' + U_PAS)), 'both is stored too');
  finally
    { back to no setting }
    TFile.Copy(Unset, FRig.Repo, True);
  end;
end;

procedure TDLV270OrmBinUpdate.WrongValuesAreRefused;
begin
  Make('wrong');
  var Before: string:= FRig.Text('wrong' + U_PAS);
  var R: TDLProcResult:= Run('wrong', [OPT_FORM, 'mstreams', '--apply']);
  Assert.AreEqual(1, R.ExitCode);
  Assert.Contains(R.Both, '--stream-form takes both, services or binary');
  R:= Run('wrong', ['--base-units', 'on', OPT_FORM, 'services', '--apply']);
  Assert.AreEqual(1, R.ExitCode);
  Assert.Contains(R.Both, '--base-units on needs --stream-form binary');
  R:= Run('wrong', ['--base-units', 'maybe', '--apply']);
  Assert.AreEqual(1, R.ExitCode);
  Assert.Contains(R.Both, '--base-units takes on or off');
  R:= FRig.Verb('adopt-regions', ['--code-dir', FRig.P('wrong\orm'), OPT_FORM, BINARY]);
  Assert.AreEqual(3, R.ExitCode, 'adopt-regions does not take the option');
  Assert.AreEqual(Before, FRig.Text('wrong' + U_PAS), False);
end;

procedure TDLV270OrmBinUpdate.BaseThatDoesNotFit;
begin
  Make('base');
  FRig.Fx.Put('base\uMicObjectBase.pas', 'unit uMicObjectBase;'#13#10'interface'#13#10'type T = class'#13#10 +
    '    function Reader(AStream: TABZMemoryStream): Boolean; virtual; abstract;'#13#10'end;'#13#10'implementation'#13#10'end.');
  var R: TDLProcResult:= Run('base', [OPT_FORM, BINARY, '--apply']);
  Assert.AreEqual(1, R.ExitCode);
  Assert.Contains(R.Both, 'still declares Writer / Reader abstract');
  Assert.AreEqual(BOTH_METHODS, Methods(FRig.Text('base' + U_PAS)), 'nothing is written');
  FRig.Fx.Put('base\IuMicObject.pas', 'unit IuMicObject;'#13#10'interface'#13#10'implementation'#13#10'end.');
  R:= Run('base', [OPT_FORM, 'services', '--apply']);
  Assert.AreEqual(1, R.ExitCode);
  Assert.Contains(R.Both, 'declares no WriteTo / ReadFrom');
end;

procedure TDLV270OrmBinUpdate.DataServicesCompile;
const
  PROGRAM_TEXT = 'program P;'#13#10'uses uBIN27_CLIENT, uBIN27_SERVER, uMicClientDataService;'#13#10'begin'#13#10'end.';
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FRig.Generate('cc', [OPT_FORM, BINARY]);
  { the class units come from cc\orm in both cases: they are the same }
  TDirectory.CreateDirectory(FRig.P('cc\base'));
  var R: TDLProcResult:= FRig.Verb('gen-orm', ['--code-dir', FRig.P('cc\base'), '--base-units', 'on', '--apply', '--no-backup', '--no-manifest']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  { a runtime of its own, which the run does not see: IuMicObject of 2.13 declares IThreadStorage }
  TFile.Copy(TDLPaths.Repo('tests\dltester\areas\v314datasvc\fixture\IuMicObject-213.pas.txt'), FRig.P('cc\base\IuMicObject.PAS'), True);
  for var Name: string in ['IuMicObject', 'uMicObjectBase'] do
  begin
    var FileName: string:= FRig.P('cc\base\' + Name + '.PAS');
    TFile.WriteAllText(FileName, TRegEx.Replace(TFile.ReadAllText(FileName), '(function [\w.<>]*(?:WriteTo|ReadFrom)\([^)]*)\)',
      '$1; pForm: TMicStreamForm)'), TEncoding.ASCII);
  end;
  Edit('cc\base\uMicStreamTypes.PAS', #13#10'type'#13#10, #13#10'type'#13#10'  TMicStreamForm = (msfMStreams, msfBinary);'#13#10);
  FRig.Fx.Put('cc\P.dpr', PROGRAM_TEXT);
  R:= TT4eDcc.Dcc64(FRig.P('cc'), 'P.dpr', '-Q -B -CC -NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml -Ubase;cli;srv;orm;' +
    TDLPaths.Repo('tests\fieldrepo\ormgen'));
  Assert.Contains(R.Both, 'BUILD_EXITCODE=0');
end;

procedure TDLV270OrmBinUpdate.TestsWithoutMStreams;

  function Generated(const pForm: string): string;
  begin
    var Dir: string:= FRig.P('tests_' + pForm);
    TDirectory.CreateDirectory(Dir);
    var R: TDLProcResult:= FRig.Verb('gen-orm-tests', ['--tests-dir', Dir, '--table', 'BIN27', OPT_FORM, pForm, '--apply', '--no-backup', '--no-manifest']);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Result:= TFile.ReadAllText(TPath.Combine(Dir, 'Test.BinRoundTrip.BIN27.pas'));
  end;

begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Generated('both').Contains('MStreamsRoundTrip'), 'control');
  var Text: string:= Generated(BINARY);
  Assert.IsFalse(TRegEx.IsMatch(Text, 'MStreams|TABZMemoryStream'), TRegEx.Match(Text, '.*(?:MStreams|TABZMemoryStream).*').Value);
  Assert.Contains(Text, 'ComponentRoundTrip');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270OrmBinUpdate);

end.
