unit DLT.V230repoanchor23.RepoAnchor;

/// <summary>REPOANCHOR23 (2.3): the repository-only field-repo findings (repo-field-unused, repo-constraint-without-message) anchor on the
/// source that declares their table -- the UpdateTableName / TableName line of the dataset in the .dfm -- instead of line 1 of the binary
/// .dlrepo, which no editor, SARIF viewer or pr-report can open; the repository file is named in the message.</summary>
/// <remarks>Fixture tests\fixtures\repo-anchor\form1 (repo-ext2\form1 plus table CTRL, which the form reaches only through an unwired grid
/// column, so no dataset names it). CONTROL: the CTRL findings still fire, anchored on that column (second choice), not the dataset tier. The rules run through
/// tests\V165RepoExt2Tests.exe and the repository is built by tests\V164RepoFactsTests.exe; a missing exe fails the test. Only a scratch
/// folder is written. Category v230repoanchor23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>Anchor of the repository-only field-repo findings.</summary>
  [TestFixture]
  [Category('v230repoanchor23')]
  TDLTV230RepoAnchorTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure RepoAnchorCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CUnused = 'repo-field-unused';
  CNoMsg = 'repo-constraint-without-message';
  CUnusedCount = 2;   // ORDERS.UNUSED, CTRL.CUNUSED
  CNoMsgCount = 4;    // UQ_ORD2, CK_ORD, FK_ORD_CUST, UQ_CTRL
  CDfmAnchor = 'uExt2.dfm:6';
  CColAnchor = 'uExt2.dfm:78';
  CRepoNamed = 'field repository repo.dlrepo';
  CId1 = 'A1 ORDERS.UNUSED anchors on the UpdateTableName line of qryOrd';
  CId2 = 'A2 the three ORDERS constraints anchor on the UpdateTableName line of qryOrd';
  CId3 = 'A3 the dfm-anchored finding names the repository file in its message';
  CId4 = 'A4 CONTROL CTRL.CUNUSED (no dataset names CTRL) still fires, on its bound grid column colCtrl';
  CId5 = 'A5 CONTROL UQ_CTRL still fires, on the grid column colCtrl';

/// <summary>Runs a test exe with the engine folder first on PATH (sqlite3.dll).</summary>
function RunTool(const pTool: string; const pArgs: array of string): TDLProcResult;
begin
  var OldPath: string:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable('PATH', PChar(string.Join(';', [ExtractFileDir(TT3.Exe), OldPath])));
  try
    Result:= TDLProcess.Run(pTool, pArgs, '', CTimeoutMs);
  finally
    SetEnvironmentVariable('PATH', PChar(OldPath));
  end;
end;

/// <summary>Findings of one rule as 'name|file:line' keys plus their messages (index-aligned); an error line answers 'ERROR: ...'.</summary>
function Found(const pRules, pDir, pDb, pRule: string; out pMessages: TArray<string>): TArray<string>;
begin
  Result:= nil;
  pMessages:= nil;
  var Re: TRegEx:= TRegEx.Create('^(\S+) is in|constraint (\S+) of');
  var R: TDLProcResult:= RunTool(pRules, ['lint', pDb, '--project', TPath.Combine(pDir, 'RepoExt2.dproj'), '--rule', pRule]);
  for var L: string in R.Both.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('error'#9) then
    begin
      Result:= ['ERROR: ' + L];
      Exit;
    end
    else if L.StartsWith('finding'#9) then
    begin
      var F: TArray<string>:= L.Split([#9]);
      var M: TMatch:= Re.Match(F[6]);
      var Nm: string:= '';
      if M.Success then
        Nm:= if M.Groups[1].Value <> '' then M.Groups[1].Value else M.Groups[2].Value;
      Result:= Result + [Nm + '|' + ExtractFileName(F[2]) + ':' + F[3]];
      pMessages:= pMessages + [F[6]];
    end;
end;

/// <summary>The message of the finding with that key, or '' when it is absent.</summary>
function MessageOf(const pKeys, pMessages: TArray<string>; const pKey: string): string;
begin
  Result:= '';
  if Length(pKeys) <> Length(pMessages) then
    Exit;
  for var I: Integer:= 0 to High(pMessages) do
    if pKeys[I] = pKey then
      Exit(pMessages[I]);
end;

/// <summary>True when the key is in the list.</summary>
function Has(const pKeys: TArray<string>; const pKey: string): Boolean;
begin
  Result:= False;
  for var K: string in pKeys do
    if K = pKey then
      Exit(True);
end;

procedure TDLTV230RepoAnchorTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('RepoAnchorCheck');
  var Rules: string:= TDLPaths.Repo('tests\V165RepoExt2Tests.exe');
  var Facts: string:= TDLPaths.Repo('tests\V164RepoFactsTests.exe');
  for var P: string in [Rules, Facts] do
    if not TFile.Exists(P) then
      raise EFileNotFoundException.Create('missing: ' + P + ' -- "tests\battery.bat prepare" builds it');
  var Fx: TC4Fx:= TC4Fx.Create('repoanchor');
  try
    Fx.CopyFixture('tests\fixtures\repo-anchor\form1', 'a');
    var Dir: string:= Fx.P('a');
    var Db: string:= Fx.P('a.sqlite');
    var Rc: Integer:= TTwinKit.Eng(Fx, ['index', Dir, '--db', Db]).ExitCode;
    TDirectory.CreateDirectory(TPath.Combine(Dir, '_D-RAG'));
    TFile.WriteAllText(TPath.Combine(Dir, '_D-RAG\drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }', TEncoding.ASCII);
    RunTool(Facts, ['build-repo', TPath.Combine(Dir, 'repo.dlrepo'), TPath.Combine(Dir, 'repo.spec')]);
    FRec.Add('A0 fixture indexed', Rc = 0, 'rc=' + IntToStr(Rc));
    var UMsg, CMsg: TArray<string>;
    var U: TArray<string>:= Found(Rules, Dir, Db, CUnused, UMsg);
    var C: TArray<string>:= Found(Rules, Dir, Db, CNoMsg, CMsg);
    var UGot: string:= 'got [' + string.Join(' ; ', U) + ']';
    var CGot: string:= 'got [' + string.Join(' ; ', C) + ']';
    FRec.Add(CId1, Has(U, 'ORDERS.UNUSED|' + CDfmAnchor) and (Length(U) = CUnusedCount), UGot);
    FRec.Add(CId2, Has(C, 'UQ_ORD2|' + CDfmAnchor) and Has(C, 'CK_ORD|' + CDfmAnchor) and Has(C, 'FK_ORD_CUST|' + CDfmAnchor)
      and (Length(C) = CNoMsgCount), CGot);
    FRec.Add(CId3, MessageOf(U, UMsg, 'ORDERS.UNUSED|' + CDfmAnchor).Contains(CRepoNamed), UGot + ' msg [' + string.Join(' ; ', UMsg) + ']');
    FRec.Add(CId4, MessageOf(U, UMsg, 'CTRL.CUNUSED|' + CColAnchor).Contains(CRepoNamed), UGot + ' msg [' + string.Join(' ; ', UMsg) + ']');
    FRec.Add(CId5, MessageOf(C, CMsg, 'UQ_CTRL|' + CColAnchor).Contains(CRepoNamed), CGot + ' msg [' + string.Join(' ; ', CMsg) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230RepoAnchorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230RepoAnchorTest.RepoAnchorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('RepoAnchorCheck', ['A0 fixture indexed', CId1, CId2, CId3, CId4, CId5]);
  TDUnitX.RegisterTestFixture(TDLTV230RepoAnchorTest);

end.
