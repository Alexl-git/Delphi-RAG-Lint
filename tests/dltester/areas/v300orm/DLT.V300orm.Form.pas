unit DLT.V300orm.Form;

/// <summary>2.10: without --stream-form new ORM units have the binary stream form only, and update-orm leaves each existing unit in
/// the form it has and says so.</summary>
/// <remarks>Category v300orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.V260ormbind26.Common;

type
  /// <summary>The ORM verbs without a stream form.</summary>
  [TestFixture]
  [Category('v300orm')]
  TDLV300OrmForm = class
  strict private
    FRig: TBindRig;
    function Update(const pDir: string; const pExtra: TArray<string>): TDLProcResult;
    function UpdateNewer(const pDir: string; const pExtra: TArray<string>): TDLProcResult;
    procedure MakeNewer(const pDir: string; const pExtra: TArray<string>);
  public
    /// <summary>A repository of two tables, and r2.dlrepo: the same tables with more columns.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A project with both forms and nothing to update: no byte changes, the exit code is 0, and the output says how many units
    /// keep the older form and which option changes them.</summary>
    [Test] procedure OldProjectIsLeftAlone;
    /// <summary>The same project gets new columns: the updated units equal units generated anew with both forms.</summary>
    [Test] procedure OldProjectGetsColumnsInBothForms;
    /// <summary>A binary project gets new columns: the updated units equal units generated anew in the binary form, and the output has no
    /// line about an older form.</summary>
    [Test] procedure BinaryProjectStaysBinary;
    /// <summary>A project with one table in each form: every unit stays in its own.</summary>
    [Test] procedure MixedProjectKeepsEachForm;
    /// <summary>A project whose services only are binary stays that way.</summary>
    [Test] procedure ServicesProjectStays;
    /// <summary>Base classes that do not fit the binary form do not stop update-orm; they stop gen-orm, which names the default and
    /// --stream-form both.</summary>
    [Test] procedure OldBaseStopsOnlyNewUnits;
    /// <summary>gen-orm in a folder with older units: the output counts those it replaces and the others beside them. Control: with a
    /// form on the command line it says nothing.</summary>
    [Test] procedure NewUnitsBesideOldOnes;
    /// <summary>gen-dataservice beside a client base unit that sends the older form: a warning names the unit and the way out.</summary>
    [Test] procedure OldClientBaseIsNamed;
    /// <summary>update-orm --stream-form binary lists a call of Writer behind a cast, as it lists the call of a variable.</summary>
    [Test] procedure CallBehindCastIsListed;
    /// <summary>The JSON plan marks the units that keep the older form.</summary>
    [Test] procedure JsonMarksKeptUnits;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, System.Generics.Collections, DLT.Paths;

const
  AREA = 'v300orm';
  NEWER = 'r2.dlrepo';
  OPT_FORM = '--stream-form';
  BOTH = 'both';
  BINARY = 'binary';
  APPLY = '--apply';
  CLASS_PAS = '\orm\uBIN27.PAS';
  KEPT_LINE = 'hold the older form (MStreams, Writer / Reader) and keep it';
  PAT_OLD = '(?i)MStreams|TABZMemoryStream';

procedure TDLV300OrmForm.SetupFixture;
begin
  FRig:= TBindRig.Create('v300ormform', AREA, 'one.sql');
  for var Args: TArray<string> in [TArray<string>.Create('init'), TArray<string>.Create('seed-fb', '--ddl', FRig.P('two.sql'), APPLY)] do
  begin
    var R: TDLProcResult:= FRig.VerbOn(FRig.P(NEWER), Args[0], Copy(Args, 1));
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  end;
end;

procedure TDLV300OrmForm.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

function TDLV300OrmForm.Update(const pDir: string; const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= FRig.Update(pDir, ['--client-dir', FRig.P(pDir + '\cli')] + pExtra);
  Assert.AreEqual(0, Result.ExitCode, pDir + ': ' + Copy(Result.Both, 1, MSG_LEN));
end;

{ update-orm of the units in pDir with the repository that has more columns }
function TDLV300OrmForm.UpdateNewer(const pDir: string; const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= FRig.VerbOn(FRig.P(NEWER), 'update-orm', ['--code-dir', FRig.P(pDir + '\orm'), '--server-dir', FRig.P(pDir + '\srv'),
    '--client-dir', FRig.P(pDir + '\cli'), '--no-backup', '--no-manifest', APPLY] + pExtra);
  Assert.AreEqual(0, Result.ExitCode, pDir + ': ' + Copy(Result.Both, 1, MSG_LEN));
end;

{ new units of the repository that has more columns }
procedure TDLV300OrmForm.MakeNewer(const pDir: string; const pExtra: TArray<string>);
begin
  for var Sub: string in ['orm', 'srv', 'cli'] do
    TDirectory.CreateDirectory(FRig.P(pDir + '\' + Sub));
  var Common: TArray<string>:= ['--code-dir', FRig.P(pDir + '\orm'), APPLY, '--no-backup', '--no-manifest'];
  var R: TDLProcResult:= FRig.VerbOn(FRig.P(NEWER), 'gen-orm', Common + pExtra);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  R:= FRig.VerbOn(FRig.P(NEWER), 'gen-dataservice', Common + ['--server-dir', FRig.P(pDir + '\srv'), '--client-dir', FRig.P(pDir + '\cli')] + pExtra);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
end;

{ a unit without interface ids and empty lines, its uses clauses sorted: an updated clause keeps its order }
function Comparable(const pFile: string): string;
const
  PAT_USES = '(?is)^uses\s([^;]*);';
begin
  var Text: string:= TRegEx.Replace(TFile.ReadAllText(pFile), '\{[0-9A-F]{8}-[0-9A-F-]{27}\}', '');
  var Parts: TArray<string>:= [TRegEx.Replace(TRegEx.Replace(Text, PAT_USES, '', [roMultiLine]), '(?:\r\n){2,}', #13#10)];
  for var M: TMatch in TRegEx.Matches(Text, PAT_USES, [roMultiLine]) do
  begin
    var Units: TArray<string>:= M.Groups[1].Value.Replace(#13#10, '').Replace(' ', '').Split([',']);
    TArray.Sort<string>(Units);
    Parts:= Parts + [string.Join(',', Units)];
  end;
  Result:= string.Join(#13#10, Parts);
end;

{ every unit of the tables in pLeft against the one in pRight }
procedure SameUnits(const pRig: TBindRig; const pLeft, pRight: string);
begin
  var Count: Integer:= 0;
  for var FileName: string in TDirectory.GetFiles(pRig.P(pLeft), '?BIN27*.PAS', TSearchOption.soAllDirectories) do
  begin
    Inc(Count);
    Assert.AreEqual(Comparable(FileName.Replace('\' + pLeft + '\', '\' + pRight + '\')), Comparable(FileName), False, FileName);
  end;
  Assert.AreEqual(8, Count, 'interface, class, server and client unit of two tables');
end;

function Texts(const pRig: TBindRig; const pDir: string): string;
begin
  var Parts: TArray<string>:= [];
  for var FileName: string in TDirectory.GetFiles(pRig.P(pDir), '*.PAS', TSearchOption.soAllDirectories) do
    Parts:= Parts + [FileName, TFile.ReadAllText(FileName)];
  Result:= string.Join(#10, Parts);
end;

procedure TDLV300OrmForm.OldProjectIsLeftAlone;
begin
  FRig.Generate('old', [OPT_FORM, BOTH]);
  var Before: string:= Texts(FRig, 'old');
  var R: TDLProcResult:= Update('old', [APPLY]);
  Assert.AreEqual(Before, Texts(FRig, 'old'), False);
  Assert.Contains(R.Both, '0 new, 0 changed');
  Assert.Contains(R.Both, KEPT_LINE);
  Assert.Contains(R.Both, '--stream-form binary');
end;

procedure TDLV300OrmForm.OldProjectGetsColumnsInBothForms;
begin
  FRig.Generate('oldcol', [OPT_FORM, BOTH]);
  MakeNewer('oldnew', [OPT_FORM, BOTH]);
  UpdateNewer('oldcol', []);
  SameUnits(FRig, 'oldcol', 'oldnew');
  Assert.IsTrue(TRegEx.IsMatch(FRig.Text('oldcol' + CLASS_PAS), PAT_OLD), 'control');
end;

procedure TDLV300OrmForm.BinaryProjectStaysBinary;
begin
  FRig.Generate('bin', [OPT_FORM, BINARY]);
  MakeNewer('binnew', [OPT_FORM, BINARY]);
  var R: TDLProcResult:= UpdateNewer('bin', []);
  SameUnits(FRig, 'bin', 'binnew');
  Assert.IsFalse(TRegEx.IsMatch(Texts(FRig, 'bin'), PAT_OLD), 'the older form came back');
  Assert.IsFalse(R.Both.Contains(KEPT_LINE), R.Both);
end;

procedure TDLV300OrmForm.MixedProjectKeepsEachForm;
begin
  FRig.Generate('mixed', [OPT_FORM, BOTH, '--table', 'BIN27']);
  FRig.Generate('mixed', [OPT_FORM, BINARY, '--table', 'BIN27B']);
  MakeNewer('mixboth', [OPT_FORM, BOTH]);
  MakeNewer('mixbin', [OPT_FORM, BINARY]);
  UpdateNewer('mixed', []);
  Assert.AreEqual(Comparable(FRig.P('mixboth' + CLASS_PAS)), Comparable(FRig.P('mixed' + CLASS_PAS)), False);
  for var Name: string in ['\orm\uBIN27B.PAS', '\srv\uBIN27B_SERVER.PAS'] do
    Assert.AreEqual(Comparable(FRig.P('mixbin' + Name)), Comparable(FRig.P('mixed' + Name)), False, Name);
end;

procedure TDLV300OrmForm.ServicesProjectStays;
begin
  FRig.Generate('srv', [OPT_FORM, 'services']);
  var Before: string:= Texts(FRig, 'srv');
  Assert.IsTrue(Before.Contains('uMicFieldHelpers') and Before.Contains('TABZMemoryStream'), 'control');
  Update('srv', [APPLY]);
  Assert.AreEqual(Before, Texts(FRig, 'srv'), False);
end;

procedure TDLV300OrmForm.OldBaseStopsOnlyNewUnits;
begin
  FRig.Generate('base', [OPT_FORM, BOTH]);
  TFile.WriteAllText(FRig.P('base\uMicObjectBase.pas'), 'unit uMicObjectBase;'#13#10'interface'#13#10'type T = class'#13#10 +
    '    function Reader(AStream: TABZMemoryStream): Boolean; virtual; abstract;'#13#10'end;'#13#10'implementation'#13#10'end.', TEncoding.ASCII);
  Assert.Contains(Update('base', [APPLY]).Both, KEPT_LINE);
  var R: TDLProcResult:= FRig.Verb('gen-orm', ['--code-dir', FRig.P('base\orm'), APPLY]);
  Assert.AreEqual(1, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.Contains(R.Both, 'the default since 2.10');
  Assert.Contains(R.Both, '--stream-form both');
  Assert.IsTrue(TRegEx.IsMatch(FRig.Text('base' + CLASS_PAS), PAT_OLD), 'nothing is written');
end;

procedure TDLV300OrmForm.NewUnitsBesideOldOnes;
const
  REPLACED = '1 existing unit(s) hold the older form';
  BESIDE = '1 other unit(s) in ';
begin
  FRig.Generate('beside', [OPT_FORM, BOTH]);
  { the helper unit of the older form names it too, and the interface unit has the type of the picture }
  for var Name: string in ['uMicStreamFields.PAS', 'iBIN27.PAS'] do
    if TFile.Exists(FRig.P('beside\orm\' + Name)) then
      TFile.Delete(FRig.P('beside\orm\' + Name));
  var Args: TArray<string>:= ['--code-dir', FRig.P('beside\orm'), '--table', 'BIN27'];
  var R: TDLProcResult:= FRig.Verb('gen-orm', Args);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains(REPLACED) and R.Both.Contains(BESIDE), Copy(R.Both, 1, MSG_LEN));
  for var Name: string in [BOTH, BINARY] do
  begin
    R:= FRig.Verb('gen-orm', Args + [OPT_FORM, Name]);
    Assert.IsFalse(R.Both.Contains('hold the older form'), Name);
  end;
end;

procedure TDLV300OrmForm.OldClientBaseIsNamed;
begin
  FRig.Generate('client', [OPT_FORM, BOTH]);
  var R: TDLProcResult:= FRig.Verb('gen-dataservice', ['--code-dir', FRig.P('client\orm'), '--server-dir', FRig.P('client\srv'), '--client-dir',
    FRig.P('client\cli')]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(TRegEx.IsMatch(R.Both, 'warning [^\r\n]*uMicClientDataService\.PAS: WARNING[^\r\n]*--stream-form services'), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV300OrmForm.CallBehindCastIsListed;
begin
  FRig.Generate('cast', [OPT_FORM, BOTH]);
  TFile.WriteAllText(FRig.P('cast\orm\uHand.pas'), 'unit uHand;'#13#10'interface'#13#10'implementation'#13#10'uses uBIN27;'#13#10 +
    'procedure Send(pRow: TObject; pStream: TABZMemoryStream);'#13#10'begin'#13#10'  (pRow as TmcBIN27).Writer(pStream);'#13#10 +
    '  TmcBIN27(pRow).Reader(pStream);'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  var R: TDLProcResult:= FRig.Update('cast', ['--client-dir', FRig.P('cast\cli'), OPT_FORM, BINARY]);
  Assert.IsTrue(R.Both.Contains('uHand.pas(7): calls (pRow as TmcBIN27).Writer(...)'), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains('uHand.pas(8): calls TmcBIN27(pRow).Reader(...)'), 'control');
end;

procedure TDLV300OrmForm.JsonMarksKeptUnits;
begin
  FRig.Generate('json', [OPT_FORM, BOTH]);
  Assert.Contains(Update('json', ['--json']).StdOut, '"stream_form_kept":true');
  Assert.IsFalse(Update('json', ['--json', OPT_FORM, BOTH]).StdOut.Contains('stream_form_kept'), 'control: the form is named');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300OrmForm);

end.