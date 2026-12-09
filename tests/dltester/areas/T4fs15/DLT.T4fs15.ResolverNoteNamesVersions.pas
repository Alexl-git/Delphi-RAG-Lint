unit DLT.T4fs15.ResolverNoteNamesVersions;

/// <summary>Twin of run_resolver_note_names_versions.ps1 (Gitea drag-lint#19): the resolver freshness note that `query` prints on an index whose edges came from another resolver names the exact product version `--version` prints and never calls the resolver fingerprint "this build". Three cases (OLDER stamp, NEWER stamp, NO stamp) age the fixture DB's schema_meta.resolver_fingerprint, then assert: a note is printed; it contains "drag-lint &lt;product&gt;"; it has no "this build is r=" / "this build (r="; CONTROL: it carries the engine's own fingerprint r=n.n.n and (OLDER / NEWER only) the stored one.</summary>
/// <remarks>Twin of run_resolver_note_names_versions.ps1, check for check (2 + 3 x 4 + 2 = 16 checks; the runner's loop labels are recorded once per case under a "CASE xxx:" prefix). The runner's DlSqlite UPDATE / DELETE is FireDAC SQLite on a scratch DB; every engine call is spawned (TDLProcess) from the scratch folder (the runner's neutral cwd), stdout and stderr merged as the runner's 2&gt;&amp;1. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolver_note_names_versions.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15ResolverNoteNamesVersionsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15ResolverNoteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdVersion = '--version names a product version';
  IdIndexed = 'the fixture indexed';
  CaseNames: array[0..2] of string = ('OLDER stamp', 'NEWER stamp', 'NO stamp');
  CaseStamps: array[0..2] of string = ('r=0.0.1-ancient;schema=21', 'r=99.0.0-future;schema=23', '-');
  CaseWants: array[0..2] of string = ('r=0\.0\.1-ancient', 'r=99\.0\.0-future', '');
  LblNote = 'a resolver note is printed';
  LblVer = 'it names the product version --version prints';
  LblNever = 'it never calls the resolver fingerprint "this build"';
  LblCtl1 = 'CONTROL: it carries the engine''s resolver fingerprint';
  LblCtl2 = 'CONTROL: and the stored one';
  UCallee = 'unit uCallee;'#10'interface'#10'procedure Target;'#10'implementation'#10'procedure Target;'#10'begin'#10'end;'#10'end.'#10;

function CaseId(pCase: Integer; const pLabel: string): string;
begin
  Result:= 'CASE ' + CaseNames[pCase] + ': ' + pLabel;
end;

function AllIds: TArray<string>;
begin
  Result:= [IdVersion, IdIndexed];
  for var C: Integer:= 0 to High(CaseNames) do
  begin
    Result:= Result + [CaseId(C, LblNote), CaseId(C, LblVer), CaseId(C, LblNever), CaseId(C, LblCtl1)];
    if CaseWants[C] <> '' then Result:= Result + [CaseId(C, LblCtl2)];
  end;
end;

procedure SetResolverStamp(const pDb, pStamp: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    if pStamp = '-' then C.ExecSQL('DELETE FROM schema_meta WHERE key=''resolver_fingerprint''')
    else C.ExecSQL('UPDATE schema_meta SET value=''' + pStamp.Replace('''', '''''') + ''' WHERE key=''resolver_fingerprint''');
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLT4fs15ResolverNoteNamesVersionsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-resnote');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    Fx.Put('src\uCallee.pas', UCallee);
    var Db: string:= TT4fDb.Guard(Fx.P('note.sqlite'));

    var VerRun: TDLProcResult:= TDLProcess.Run(Eng, ['--version'], Work);
    var VerLine: string:= '';
    var VerLines: TArray<string>:= VerRun.Both.Replace(#13#10, #10).Split([#10]);
    if Length(VerLines) > 0 then VerLine:= VerLines[0].Trim;
    var Product: string:= '';
    var M: TMatch:= TRegEx.Match(VerLine, '^drag-lint\s+(\S+)', [roIgnoreCase]);
    if M.Success then Product:= M.Groups[1].Value;
    FRec.Add(IdVersion, Product <> '', VerLine);

    TDLProcess.Run(Eng, ['index', Fx.P('src'), '--db', Db], Work);
    FRec.Add(IdIndexed, TFile.Exists(Db), Db);
    if not TFile.Exists(Db) then Exit;

    for var C: Integer:= 0 to High(CaseNames) do
    begin
      SetResolverStamp(Db, CaseStamps[C]);  // dl:ok query-in-loop@1250 -- REVIEWED 2026-12-09 DTEST4F: one stamp write per case on a scratch DB, as the runner does
      var Q: TDLProcResult:= TDLProcess.Run(Eng, ['query', '--name', 'Target', '--db', Db, '--exact'], Work);
      var Note: string:= '';
      for var L: string in Q.Both.Replace(#13#10, #10).Split([#10]) do
        if TRegEx.IsMatch(L, '^\s*resolver:', [roIgnoreCase]) then
        begin
          if Note <> '' then Note:= Note + ' ';  // dl:ok concat-in-loop@98a1 -- REVIEWED 2026-12-09 DTEST4F: a few output lines, not a hot path
          Note:= Note + L;  // dl:ok concat-in-loop@a05a -- REVIEWED 2026-12-09 DTEST4F: a few output lines, not a hot path
        end;
      FRec.Add(CaseId(C, LblNote), Note <> '', Note);
      FRec.Add(CaseId(C, LblVer), (Product <> '') and Note.Contains('drag-lint ' + Product), 'want ''drag-lint ' + Product + ''' in: ' + Note);
      FRec.Add(CaseId(C, LblNever), not TRegEx.IsMatch(Note, 'this build( is|\s*\()\s*r=', [roIgnoreCase]), Note);
      FRec.Add(CaseId(C, LblCtl1), TRegEx.IsMatch(Note, 'r=\d+\.\d+\.\d+', [roIgnoreCase]), Note);
      if CaseWants[C] <> '' then FRec.Add(CaseId(C, LblCtl2), TRegEx.IsMatch(Note, CaseWants[C], [roIgnoreCase]), Note);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15ResolverNoteNamesVersionsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15ResolverNoteNamesVersionsTest.T1S15ResolverNoteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15ResolverNoteCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs15ResolverNoteNamesVersionsTest);

end.
