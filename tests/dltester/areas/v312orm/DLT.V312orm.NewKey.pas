unit DLT.V312orm.NewKey;

/// <summary>2.12 lane ORM312: --new-key-reply. A client unit sends a new row with the key 0, the server draws the key and answers with it.</summary>
/// <remarks>The programs run on a private embedded Firebird 4; the pipe is a call in the same program. Category v312orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>Generator, update-orm, and old and new clients and servers together.</summary>
  [TestFixture]
  [Category('v312orm')]
  TDLV312OrmNewKey = class
  strict private
    FRig: TOrmRig;
    procedure Generate(const pMore: TArray<string>; const pBeginEnd: string = 'off');
    procedure OwnSaveUnit;
    function Update(const pMore: TArray<string>; pExitCode: Integer = 0): string;
    function RunClient(pNew: Boolean): string;
    function Client(const pTable: string = 'USUAL_SEQ'): string;
  public
    /// <summary>A repository with sequences and identity columns.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>gen-dataservice --new-key-reply: the key of a new row comes back, another key is stored as before, a lost reply sends nothing
    /// again, an older server gives a clear message.</summary>
    /// <param name="pBeginEnd">The value of --begin-end.</param>
    [TestCase('Short', 'off')]
    [TestCase('Blocks', 'on')]
    procedure NewUnits(const pBeginEnd: string);
    /// <summary>Without the option the client refuses the key 0 as before, and works with an older and a newer server.</summary>
    [Test] procedure OldClientWorksWithBothServers;
    /// <summary>update-orm --new-key-reply on units on the shared base class: preview, apply, a later run without the option keeps it, undo.
    /// </summary>
    [Test] procedure SharedSaveIsUpdated;
    /// <summary>The same for a client unit with its own Save, as TableTools wrote it.</summary>
    [Test] procedure OwnSaveIsUpdated;
    /// <summary>A table whose key is a text gets nothing.</summary>
    [Test] procedure TextKeyStays;
    /// <summary>A Save changed by hand, a key check changed by hand and a server that draws no number are named; the client then keeps asking
    /// for a key.</summary>
    /// <param name="pFile">The unit.</param>
    /// <param name="pFrom">A text of it.</param>
    /// <param name="pTo">What stands there instead.</param>
    /// <param name="pSaid">What the run says.</param>
    [TestCase('Save', 'CLIENT|  Obj.Modified:= False;|  Obj.SetModified(False);|Save is not the generated one', '|')]
    [TestCase('Check', 'CLIENT|must be > 0''); Exit; end;|must be > 0''); Beep; Exit; end;|region CL-SAVE is kept', '|')]
    [TestCase('Server', 'SERVER|Obj.ID:= NextSequence(|Obj.ID:= MyNumber(|draws no number', '|')]
    procedure HandCodeStays(const pFile, pFrom, pTo, pSaid: string);
    /// <summary>Without uMicClientDataService in the folders a unit on it stays as it is.</summary>
    [Test] procedure NoBaseUnit;
    /// <summary>The other verbs refuse the option.</summary>
    [Test] procedure OtherVerbsRefuse;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Paths, DLT.V270ormbin27.Common, DLT.V312orm.Numbers;

const
  REPO = 'n.dlrepo';
  UNITS = 'orm';
  RUNS = 'runs';
  SCRIPT = 'numbers.sql';
  OPTION = '--new-key-reply';
  REGION = 'CL-NEWKEY';
  BASE_UNIT = UNITS + '\uMicClientDataService.PAS';
  SERVER_UNIT = UNITS + '\uUSUAL_SEQ_SERVER.PAS';
  CLIENT_UNIT = UNITS + '\uUSUAL_SEQ_CLIENT.PAS';
  { regions with hand code were left as they are }
  EXIT_KEPT = 4;

procedure TDLV312OrmNewKey.Setup;
begin
  FRig:= TOrmRig.Create('v312newkey', FIXTURE_312);
  FRig.NewRepository(REPO, SCRIPT);
end;

procedure TDLV312OrmNewKey.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV312OrmNewKey.Generate(const pMore: TArray<string>; const pBeginEnd: string);
begin
  var Dir: string:= FRig.Fx.P(UNITS);
  TDirectory.CreateDirectory(Dir);
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fieldrepo\ormgen'), '*.pas') do
    TFile.Copy(FileName, TPath.Combine(Dir, TPath.GetFileName(FileName)));
  TFile.Copy(FRig.Fx.P('uPipeClientConnection.pas'), TPath.Combine(Dir, 'uPipeClientConnection.pas'), {overwrite=}True);
  var Common: TArray<string>:= ['--code-dir', Dir, '--stream-form', 'both', '--no-manifest', '--no-backup', '--begin-end', pBeginEnd, '--apply'];
  FRig.Verb(REPO, ['gen-orm'] + Common);
  FRig.Verb(REPO, ['gen-dataservice', '--server-dir', Dir, '--client-dir', Dir] + Common + pMore);
end;

procedure TDLV312OrmNewKey.OwnSaveUnit;
begin
  FRig.Fx.Put(CLIENT_UNIT, FRig.Fx.Text('OldClient_CLIENT.pas'));
end;

function TDLV312OrmNewKey.Update(const pMore: TArray<string>; pExitCode: Integer): string;
begin
  var Dir: string:= FRig.Fx.P(UNITS);
  var Common: TArray<string>:= ['update-orm', '--code-dir', Dir, '--server-dir', Dir, '--client-dir', Dir];
  Result:= FRig.Verb(REPO, Common + pMore, pExitCode).Both;
end;

function TDLV312OrmNewKey.RunClient(pNew: Boolean): string;
begin
  if not pNew then
    FRig.Fx.Put('NewKey.dpr', FRig.Fx.Text('NewKey.dpr').Replace('NEW_CLIENT = True', 'NEW_CLIENT = False'));
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'NewKey', FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Result:= StartOnFirebird(FRig.Fx, 'out', 'NewKey', SCRIPT);
end;

function TDLV312OrmNewKey.Client(const pTable: string): string;
begin
  Result:= FRig.Fx.Text(UNITS + '\u' + pTable + '_CLIENT.PAS');
end;

procedure TDLV312OrmNewKey.NewUnits(const pBeginEnd: string);
begin
  Generate([OPTION], pBeginEnd);
  Assert.Contains(Client, REGION);
  Assert.Contains(RunClient(True), 'ALL OK');
  Assert.Contains(Update(['--begin-end', pBeginEnd]), '0 new, 0 changed', 'the units are as generated');
end;

procedure TDLV312OrmNewKey.OldClientWorksWithBothServers;
begin
  Generate([]);
  Assert.DoesNotContain(Client, REGION);
  Assert.DoesNotContain(FRig.Fx.Text(BASE_UNIT), 'TakeNewKey');
  Assert.Contains(RunClient(False), 'ALL OK');
end;

procedure TDLV312OrmNewKey.SharedSaveIsUpdated;
begin
  Generate([]);
  var OldClient: string:= Client;
  var OldBase: string:= FRig.Fx.Text(BASE_UNIT);
  Assert.Contains(Update([]), '0 new, 0 changed', 'control: without the option nothing changes');
  Assert.Contains(Update([OPTION]), 'the key 0 of a new row', 'the preview');
  Assert.AreEqual(OldClient, Client, 'a preview writes nothing');
  Update([OPTION, '--apply', '--no-backup', '--run-dir', FRig.Fx.P(RUNS)]);
  Assert.Contains(Client, REGION);
  Assert.Contains(FRig.Fx.Text(BASE_UNIT), 'TakeNewKey');
  Assert.Contains(RunClient(True), 'ALL OK');
  Assert.Contains(Update([]), '0 new, 0 changed', 'a later run without the option');
  Assert.Contains(Update([OPTION]), '0 new, 0 changed', 'a later run with it');
  FRig.Verb(REPO, ['restore', '--run', TDirectory.GetDirectories(FRig.Fx.P(RUNS))[0], '--run-dir', FRig.Fx.P(RUNS), '--apply']);
  Assert.AreEqual(OldClient, Client, 'undone');
  Assert.AreEqual(OldBase, FRig.Fx.Text(BASE_UNIT), 'undone, the base unit');
end;

procedure TDLV312OrmNewKey.OwnSaveIsUpdated;
begin
  Generate([]);
  OwnSaveUnit;
  Update(['--apply', '--no-backup', '--no-manifest']);
  Assert.DoesNotContain(Client, REGION, 'control: without the option');
  Assert.Contains(Client, 'if Obj.ID <= 0 then KeyError');
  OwnSaveUnit;
  Update([OPTION, '--apply', '--no-backup', '--no-manifest']);
  Assert.Contains(Client, REGION);
  Assert.Contains(RunClient(True), 'ALL OK');
  Assert.Contains(Update([]), '0 new, 0 changed', 'a later run without the option');
end;

procedure TDLV312OrmNewKey.TextKeyStays;
begin
  Generate([OPTION]);
  Assert.DoesNotContain(Client('ID_BESIDE'), REGION);
  Assert.Contains(Client('ID_ALWAYS'), REGION, 'control');
end;

procedure TDLV312OrmNewKey.HandCodeStays(const pFile, pFrom, pTo, pSaid: string);
begin
  Generate([]);
  OwnSaveUnit;
  var FileName: string:= if pFile = 'CLIENT' then CLIENT_UNIT else SERVER_UNIT;
  var Text: string:= FRig.Fx.Text(FileName);
  Assert.Contains(Text, pFrom);
  FRig.Fx.Put(FileName, Text.Replace(pFrom, pTo));
  var Output: string:= Update([OPTION, '--apply', '--no-backup', '--no-manifest'], EXIT_KEPT);
  Assert.Contains(Output, pSaid);
  Assert.DoesNotContain(Client, REGION);
  Assert.IsTrue(TRegEx.IsMatch(Client, 'if Obj\.ID <= 0 then'), 'the client asks for a key');
end;

procedure TDLV312OrmNewKey.NoBaseUnit;
begin
  Generate([]);
  TFile.Delete(FRig.Fx.P(BASE_UNIT));
  Assert.Contains(Update([OPTION, '--apply', '--no-backup', '--no-manifest'], EXIT_KEPT), 'is not in the folders of this run');
  Assert.DoesNotContain(Client, REGION);
end;

procedure TDLV312OrmNewKey.OtherVerbsRefuse;
begin
  FRig.Verb(REPO, ['gen-orm', OPTION, '--code-dir', FRig.Fx.P('.')], {pExitCode=}3);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV312OrmNewKey);

end.
