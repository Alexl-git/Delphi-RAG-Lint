unit DLT.V316fieldrepo.DbMessages;

/// <summary>2.16: what drag-lint says when a Firebird database is not opened: which one, why, and never the password.</summary>
/// <remarks>Spec: docs\wiki\repo-compare-db.md, "When a database cannot be read". The texts of Firebird are measured with fbclient 4.0.
/// Category v316fieldrepo.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DRagLint.Sql.FbConnString.FbOpenProblem and FbPlaceOf, and compare-db on files that are not there. No database is
  /// opened.</summary>
  [TestFixture]
  [Category('v316fieldrepo')]
  TDLV316DbMessages = class
  strict private
    FDir: string;
    function Problem(const pFile, pSaid: string): string;
  public
    /// <summary>A work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Server, port and file; no user, no password; '' without a Database.</summary>
    [Test] procedure P1_Place;
    /// <summary>A missing file, a missing folder, a folder instead of a file, a file held by another program.</summary>
    [Test] procedure F1_TheFileItself;
    /// <summary>Server, login, no database, another version: by the text of Firebird, which follows the reason on the same line.</summary>
    [Test] procedure F2_WhatFirebirdSays;
    /// <summary>A message without a known reason keeps the place and the text.</summary>
    [Test] procedure F3_UnknownReason;
    /// <summary>compare-db names both databases in its first line and in the problem of each, also when none can be read; the password
    /// is not printed.</summary>
    [Test] procedure C1_CompareNamesBoth;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DRagLint.Sql.FbConnString,
  DLT.Engine,
  DLT.WorkDir;

const
  LOGIN = ';User_Name=SYSDBA;Password=Kx3s3cr3tPw';
  SAID_IO = '[FireDAC][Phys][FB]I/O error during "CreateFile (open)" operation for file "X"'#13#10'Error while trying to open file';

procedure TDLV316DbMessages.Setup;
begin
  FDir := TDLWorkDir.New('v316dbmsg');
end;

procedure TDLV316DbMessages.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV316DbMessages.Problem(const pFile, pSaid: string): string;
begin
  Result := FbOpenProblem(pSaid, 'Database=' + TPath.Combine(FDir, pFile) + LOGIN);
  Assert.DoesNotContain(Result, 'SYSDBA');
  Assert.DoesNotContain(Result, #10);
end;

procedure TDLV316DbMessages.P1_Place;
begin
  Assert.AreEqual('C:\d\a.fdb', FbPlaceOf('Database=C:\d\a.fdb' + LOGIN));
  Assert.AreEqual('srv:C:\d\a.fdb', FbPlaceOf(' server = srv ; database = C:\d\a.fdb' + LOGIN));
  Assert.AreEqual('srv/3051:orders', FbPlaceOf('Server=srv;Port=3051;Database=orders'));
  Assert.AreEqual('', FbPlaceOf('Server=srv' + LOGIN));
end;

procedure TDLV316DbMessages.F1_TheFileItself;
var
  VHeld: TFileStream;
begin
  Assert.StartsWith(TPath.Combine(FDir, 'none.fdb') + ' cannot be opened: there is no such file. Firebird: I/O error during', Problem('none.fdb', SAID_IO));
  Assert.Contains(Problem('nn\none.fdb', SAID_IO), 'cannot be opened: the folder does not exist. ');
  Assert.Contains(FbOpenProblem(SAID_IO, 'Database=' + FDir), 'this is a folder, not a database file');
  VHeld := TFileStream.Create(TPath.Combine(FDir, 'held.fdb'), fmCreate or fmShareExclusive);
  try
    Assert.Contains(Problem('held.fdb', SAID_IO), 'the file is open in another program');
  finally
    VHeld.Free;
  end;
  Assert.DoesNotContain(Problem('held.fdb', SAID_IO), 'another program', 'control: the same file, closed');
end;

procedure TDLV316DbMessages.F2_WhatFirebirdSays;
const
  SERVER = 'Server=srv;Database=C:\d\a.fdb' + LOGIN;
begin
  Assert.StartsWith('srv:C:\d\a.fdb cannot be opened: the server srv does not answer',
    FbOpenProblem('[FireDAC][Phys][FB]Unable to complete network request to host "srv".'#10'Failed to establish a connection.', SERVER));
  Assert.Contains(FbOpenProblem('[FireDAC][Phys][FB]Your user name and password are not defined. Ask your database administrator.', SERVER),
    'the user name or the password is wrong. Firebird: Your user name');
  Assert.Contains(FbOpenProblem(SAID_IO, SERVER), 'the path counts on the server, not on this PC');
  Assert.Contains(FbOpenProblem('unsupported on-disk structure for file X; found 12.2, support 13.0', SERVER), 'of another Firebird version');
  TFile.WriteAllText(TPath.Combine(FDir, 'text.fdb'), 'no database');
  Assert.Contains(Problem('text.fdb', '[FireDAC][Phys][FB]file X is not a valid database'), 'the file is no Firebird database');
  Assert.AreEqual('the connection names no Database', FbOpenProblem('file  is not a valid database', LOGIN));
end;

procedure TDLV316DbMessages.F3_UnknownReason;
begin
  Assert.AreEqual('srv:orders cannot be opened: something else', FbOpenProblem('[FireDAC][Phys][FB]something'#13#10' else ', 'Server=srv;Database=orders'));
end;

procedure TDLV316DbMessages.C1_CompareNamesBoth;
var
  VR: TDLRunResult;
  VOne, VTwo: string;
begin
  VOne := TPath.Combine(FDir, 'one.fdb');
  VTwo := TPath.Combine(FDir, 'two.fdb');
  VR := TDLEngine.Run(['repo', 'compare-db', '--connection', 'Database=' + VOne + LOGIN, '--other-connection', 'Database=' + VTwo + LOGIN], FDir);
  Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'repo compare-db: ' + VOne + ' and ' + VTwo);
  if VR.Both.Contains('vendor library') then
    Exit; // no fbclient.dll on this PC: the first line is all there is
  Assert.Contains(VR.Both, 'the first database cannot be read: ' + VOne + ' cannot be opened: there is no such file');
  Assert.Contains(VR.Both, 'the second database cannot be read: ' + VTwo + ' cannot be opened: there is no such file');
  Assert.DoesNotContain(VR.Both, 'Kx3s3cr3tPw');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV316DbMessages);

end.