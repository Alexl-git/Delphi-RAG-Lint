unit DLT.V314datasvc.Rows;

/// <summary>2.14 lane DATASVC314: gen-dataservice --list-delete.</summary>
/// <remarks>The programs run on a private embedded Firebird 4 with a new database. Category v314datasvc.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

const
  /// <summary>The fixture folder of the area, relative to the repository root.</summary>
  FIXTURE_314 = 'tests\dltester\areas\v314datasvc\fixture\';

type
  /// <summary>List and Delete of the _SERVER units.</summary>
  [TestFixture]
  [Category('v314datasvc')]
  TDLV314ListDelete = class
  strict private
    FRig: TOrmRig;
    procedure Services(const pMore: TArray<string>; pExitCode: Integer = 0);
    procedure Compiles(pBits: Integer; const pProgram: string);
  public
    /// <summary>A repository of rows.sql and its row classes.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>List reads every row or those of a filter, Delete removes one row and only that one; a failure is told from an empty list and
    /// leaves no transaction open.</summary>
    /// <param name="pBeginEnd">The value of --begin-end.</param>
    [TestCase('Short', 'off')]
    [TestCase('Blocks', 'on')]
    procedure RowsAreListedAndDeleted(const pBeginEnd: string);
    /// <summary>The same program compiles for Win32.</summary>
    [Test] procedure CompilesForWin32;
    /// <summary>Without the option no unit names the list service, and the unit is not written.</summary>
    [Test] procedure ControlWithoutTheOption;
    /// <summary>A later run without the option keeps List and Delete of a unit that has them.</summary>
    [Test] procedure LaterRunKeepsThem;
    /// <summary>update-orm knows a unit with List and Delete as one on the shared base: it changes nothing, and a new column gets into the
    /// list too.</summary>
    [Test] procedure UpdateFollowsTheTable;
    /// <summary>A base unit written by 2.13 serves the new units.</summary>
    [Test] procedure OldBaseUnitServes;
    /// <summary>The other verbs refuse the option.</summary>
    [Test] procedure OtherVerbsRefuse;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.V270ormbin27.Common;

const
  REPO = 'r.dlrepo';
  UNITS = 'orm';
  SCRIPT = 'rows.sql';
  OPTION = '--list-delete';
  PROG = 'ListDelete';
  LIST_UNIT = UNITS + '\uMicServerListService.PAS';
  CUSTOMER = UNITS + '\uCUSTOMER_SERVER.PAS';
  EXIT_UNKNOWN = 3;

procedure TDLV314ListDelete.Setup;
begin
  FRig:= TOrmRig.Create('v314rows', FIXTURE_314);
  FRig.NewRepository(REPO, SCRIPT);
  TDirectory.CreateDirectory(FRig.Fx.P(UNITS));
  FRig.Verb(REPO, ['gen-orm', '--code-dir', FRig.Fx.P(UNITS), '--base-units', 'on', '--save', '--no-manifest', '--no-backup', '--apply']);
end;

procedure TDLV314ListDelete.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV314ListDelete.Services(const pMore: TArray<string>; pExitCode: Integer);
begin
  var Common: TArray<string>:= ['gen-dataservice', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup',
    '--apply'];
  FRig.Verb(REPO, Common + pMore, pExitCode);
end;

procedure TDLV314ListDelete.Compiles(pBits: Integer; const pProgram: string);
begin
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, pBits, pProgram, FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
end;

procedure TDLV314ListDelete.RowsAreListedAndDeleted(const pBeginEnd: string);
begin
  Services([OPTION, '--begin-end', pBeginEnd]);
  Compiles(WIN64_BITS, PROG);
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', PROG, SCRIPT), 'ALL OK');
end;

procedure TDLV314ListDelete.CompilesForWin32;
begin
  Services([OPTION]);
  Compiles(WIN32_BITS, PROG);
end;

procedure TDLV314ListDelete.ControlWithoutTheOption;
begin
  Services([]);
  Assert.IsFalse(TFile.Exists(FRig.Fx.P(LIST_UNIT)));
  Assert.DoesNotContain(FRig.Fx.Text(CUSTOMER), 'ListService');
  Services([OPTION]);
  Assert.IsTrue(TFile.Exists(FRig.Fx.P(LIST_UNIT)));
  Assert.Contains(FRig.Fx.Text(CUSTOMER), 'class(TMicServerListService<ImcCUSTOMER>)');
end;

procedure TDLV314ListDelete.LaterRunKeepsThem;
begin
  Services([OPTION, '--table', 'CUSTOMER']);
  var Old: string:= FRig.Fx.Text(CUSTOMER);
  Services([]);
  Assert.AreEqual(Old, FRig.Fx.Text(CUSTOMER));
  Assert.DoesNotContain(FRig.Fx.Text(UNITS + '\uITEM_SERVER.PAS'), 'ListService', 'a unit that never had them');
end;

procedure TDLV314ListDelete.UpdateFollowsTheTable;
begin
  Services([OPTION]);
  var Update: TArray<string>:= ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup'];
  var Output: string:= FRig.Verb(REPO, Update).Both;
  Assert.Contains(Output, '0 new, 0 changed', Copy(Output, 1, SHOWN_LEN));
  Assert.DoesNotContain(Output, 'hand code');
  var Ddl: string:= FRig.Fx.Text(SCRIPT);
  Assert.Contains(Ddl, '  CITY VARCHAR(30),');
  FRig.Fx.Put(SCRIPT, Ddl.Replace('  CITY VARCHAR(30),', '  CITY VARCHAR(30),'#13#10'  AREA VARCHAR(30),'));
  FRig.Verb(REPO, ['refresh-schema', '--ddl', FRig.Fx.P(SCRIPT), '--apply']);
  FRig.Verb(REPO, Update + ['--apply']);
  var Text: string:= FRig.Fx.Text(CUSTOMER);
  Assert.Contains(Text, 'AREA AS AREA');
  Assert.IsTrue(TRegEx.IsMatch(Text, 'pObj\.AREA\s*:=\s*FQryLoad\.Fields\[0\]\.AsString'), 'ReadRow has the short form of a unit on the shared base');
  Compiles(WIN64_BITS, PROG);
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', PROG, SCRIPT), 'ALL OK');
end;

procedure TDLV314ListDelete.OldBaseUnitServes;
begin
  FRig.Fx.Put(UNITS + '\uMicServerDataService.PAS', FRig.Fx.Text('uMicServerDataService-213.pas'));
  FRig.Fx.Put(UNITS + '\IuMicObject.PAS', FRig.Fx.Text('IuMicObject-213.pas'));
  Services([OPTION]);
  Assert.AreEqual(FRig.Fx.Text('uMicServerDataService-213.pas'), FRig.Fx.Text(UNITS + '\uMicServerDataService.PAS'), 'it is not touched');
  Compiles(WIN64_BITS, PROG);
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', PROG, SCRIPT), 'ALL OK');
end;

procedure TDLV314ListDelete.OtherVerbsRefuse;
begin
  Assert.Contains(FRig.Verb(REPO, ['gen-orm', '--code-dir', FRig.Fx.P(UNITS), OPTION], EXIT_UNKNOWN).Both, OPTION);
  Assert.Contains(FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), OPTION], EXIT_UNKNOWN).Both, OPTION);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314ListDelete);

end.