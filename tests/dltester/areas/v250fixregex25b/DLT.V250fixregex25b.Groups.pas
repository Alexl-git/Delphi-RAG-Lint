unit DLT.V250fixregex25b.Groups;

/// <summary>FIXREGEX25B: a TMatch whose pattern did not match, or whose trailing optional group did not take part,
/// has no Groups[n]; indexing it raises ERegularExpressionError. Five sites read such a group unguarded and each
/// is reachable from a real input: the masked-source scan on a directive with no word (`{$}`), the typefacts
/// member list of a .dproj without MainSource, the hover profile line on a symbol with no check-init 'Set by:',
/// and lands-where on a class whose Tmc / TDataService_ prefix differs in case from the pattern.</summary>
/// <remarks>Each crash test is paired with a positive control that takes the ordinary path and must give the same
/// result before and after the fix. Sites found safe (Trace.Walk case selector, V166 RCE1 quantifier count) are
/// recorded in the lane NOTES, not tested. Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One crash case and its positive control per site.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixRegex25bTest = class
  public
    /// <summary>`{$}` (a directive with no word) scans without raising and counts as a directive line.</summary>
    [Test]
    procedure MaskedSourceDirectiveWithoutWord;
    /// <summary>Positive control: `{$IFDEF X}` ... `{$ENDIF}` still mark the conditional region.</summary>
    [Test]
    procedure MaskedSourceNormalDirectiveStillScans;
    /// <summary>A .dproj without MainSource lists its own .dpr name plus the DCCReference units.</summary>
    [Test]
    procedure ProjectMembersWithoutMainSource;
    /// <summary>Positive control: a .dproj with MainSource lists that main file.</summary>
    [Test]
    procedure ProjectMembersWithMainSource;
    /// <summary>`hover` under DRAGLINT_PROFILE on a symbol without a check-init writer list prints the profile line.</summary>
    [Test]
    procedure HoverProfileWithoutSetBy;
    /// <summary>Positive control: the same hover without DRAGLINT_PROFILE prints the card and no profile line.</summary>
    [Test]
    procedure HoverWithoutProfileUnchanged;
    /// <summary>lands-where on a client class `TMC...` (upper case) answers instead of raising (Groups[2] site).</summary>
    [Test]
    procedure LandsWhereUpperCaseClientPrefix;
    /// <summary>lands-where with a server class `TDATASERVICE_..._SERVER` answers instead of raising (Groups[1] site).</summary>
    [Test]
    procedure LandsWhereUpperCaseServerClass;
    /// <summary>Positive control: ordinary-case `Tmc` client and `TDataService_` server answer with the same chart.</summary>
    [Test]
    procedure LandsWhereOrdinaryCaseUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Refactor.RedundantCast,
  DRagLint.CLI.TypeFacts,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURES = 'tests\fixtures\fixregex25b';
  CRLF = #13#10;

procedure TDLFixRegex25bTest.MaskedSourceDirectiveWithoutWord;
begin
  var Src: TMaskedSource:= TMaskedSource.CreateFromText('unit U;' + CRLF + '{$}' + CRLF + 'interface' + CRLF);
  try
    Assert.IsTrue(Src.DirAt[2], 'line 2 holds a directive comment');
  finally
    Src.Free;
  end;
end;

procedure TDLFixRegex25bTest.MaskedSourceNormalDirectiveStillScans;
begin
  var Src: TMaskedSource:= TMaskedSource.CreateFromText('unit U;' + CRLF + '{$IFDEF X}' + CRLF + 'var A: Integer;' + CRLF + '{$ENDIF}' + CRLF);
  try
    Assert.IsTrue(Src.DirAt[2], 'IFDEF line is a directive');
    Assert.IsTrue(Src.CondAt[3], 'the line between IFDEF and ENDIF is conditional');
    Assert.IsTrue(Src.DirAt[4], 'ENDIF line is a directive');
  finally
    Src.Free;
  end;
end;

{ Writes a .dproj with the given body into a scratch dir and returns the member list of ProjectMemberFiles. }
function MembersOf(const pBody: string; out pDir: string): TArray<string>;
begin
  pDir:= TDLWorkDir.New('fixregex25b');
  var Proj: string:= TPath.Combine(pDir, 'Prj.dproj');
  TFile.WriteAllText(Proj, '<Project>' + CRLF + pBody + '</Project>' + CRLF, TEncoding.ASCII);
  Result:= ProjectMemberFiles(Proj);
end;

procedure TDLFixRegex25bTest.ProjectMembersWithoutMainSource;
begin
  var Dir: string;
  try
    var Members: TArray<string>:= MembersOf('<DCCReference Include="UnitA.pas"/>' + CRLF, Dir);
    Assert.AreEqual<Integer>(2, Length(Members), 'the default .dpr plus UnitA');
    Assert.AreEqual<string>(ExpandFileName(TPath.Combine(Dir, 'Prj.dpr')).ToLower, Members[0], 'default main = project name + .dpr');
    Assert.AreEqual<string>(ExpandFileName(TPath.Combine(Dir, 'UnitA.pas')).ToLower, Members[1]);
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLFixRegex25bTest.ProjectMembersWithMainSource;
begin
  var Dir: string;
  try
    var Members: TArray<string>:= MembersOf('<MainSource>Other.dpr</MainSource>' + CRLF + '<DCCReference Include="UnitA.pas"/>' + CRLF, Dir);
    Assert.AreEqual<Integer>(2, Length(Members));
    Assert.AreEqual<string>(ExpandFileName(TPath.Combine(Dir, 'Other.dpr')).ToLower, Members[0], 'MainSource wins');
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

{ Indexes the hover fixture and returns the db path inside pWork. }
function HoverDb(const pWork: string): string;
begin
  var Src: string:= TPath.Combine(pWork, 'src');
  TDirectory.CreateDirectory(Src);
  TFile.Copy(TDLPaths.Repo(TPath.Combine(FIXTURES, 'hover\HvFx.pas')), TPath.Combine(Src, 'HvFx.pas'), True);
  Result:= TPath.Combine(pWork, 'hv.sqlite');
  TDLEngine.Run(['index', Src, '--db', Result], pWork);
end;

procedure TDLFixRegex25bTest.HoverProfileWithoutSetBy;
begin
  var Work: string:= TDLWorkDir.New('fixregex25b');
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    var Db: string:= HoverDb(Work);
    var Txt: string:= TDLEngine.Run(['hover', '--qname', 'HvFx.TFoo.Bar', '--db', Db, '--format', 'md'], Work).Both;
    Assert.IsFalse(Txt.Contains('ERegularExpressionError'), 'no unmatched-group exception: ' + Txt.Trim);
    Assert.IsTrue(Txt.Contains('HOVER PROFILE assemble'), 'the profile line is printed: ' + Txt.Trim);
    Assert.IsTrue(Txt.Contains('set-by (check-init) -- ms'), 'no Set by solve prints the -- placeholder: ' + Txt.Trim);
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLFixRegex25bTest.HoverWithoutProfileUnchanged;
begin
  var Work: string:= TDLWorkDir.New('fixregex25b');
  SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  try
    var Db: string:= HoverDb(Work);
    var Txt: string:= TDLEngine.Run(['hover', '--qname', 'HvFx.TFoo.Bar', '--db', Db, '--format', 'md'], Work).Both;
    Assert.IsTrue(Txt.Contains('HvFx.TFoo.Bar'), 'the card names the symbol: ' + Txt.Trim);
    Assert.IsFalse(Txt.Contains('HOVER PROFILE'), 'no profile line without the variable: ' + Txt.Trim);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

{ Indexes <client> / <server> / sql fixture folders and returns the text of `ask lands-where` for the given target. }
function LandsWhere(const pClient, pServer, pTarget: string): string;
begin
  var Work: string:= TDLWorkDir.New('fixregex25b');
  try
    var Dbs: TArray<string>;
    var Names: TArray<string>:= ['client', 'server', 'sql'];
    var Dirs: TArray<string>:= [pClient, pServer, 'sql'];
    SetLength(Dbs, 3);
    for var I:= 0 to 2 do
    begin
      var Src: string:= TPath.Combine(Work, Names[I]);
      TDirectory.CreateDirectory(Src);
      for var F in TDirectory.GetFiles(TDLPaths.Repo(TPath.Combine(FIXTURES, 'landswhere\' + Dirs[I]))) do
        TFile.Copy(F, TPath.Combine(Src, ExtractFileName(F)), True);
      Dbs[I]:= TPath.Combine(Work, Names[I] + '.sqlite');
      TDLEngine.Run(['index', Src, '--db', Dbs[I]], Work);
    end;
    Result:= TDLEngine.Run(['ask', 'lands-where', '--target', pTarget, '--db', Dbs[0], '--server-db', Dbs[1], '--sql-db', Dbs[2]], Work).Both;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLFixRegex25bTest.LandsWhereUpperCaseClientPrefix;
begin
  var Txt: string:= LandsWhere('clientupper', 'serverplain', 'LwFx.TMCZZTable.NAME');
  Assert.IsFalse(Txt.Contains('ERegularExpressionError'), 'no unmatched-group exception: ' + Txt.Trim);
  Assert.IsTrue(Txt.Contains('SvFx.TDataService_ZZTABLE_SERVER.Save'), 'the server write path is found: ' + Txt.Trim);
end;

procedure TDLFixRegex25bTest.LandsWhereUpperCaseServerClass;
begin
  var Txt: string:= LandsWhere('clientnormal', 'servermixed', 'LwFx.TmcZZTable.NAME');
  Assert.IsFalse(Txt.Contains('ERegularExpressionError'), 'no unmatched-group exception: ' + Txt.Trim);
  Assert.IsTrue(Txt.Contains('SvFx.TDataService_ZZTABLE_SERVER.Save'), 'the server write path is found: ' + Txt.Trim);
end;

procedure TDLFixRegex25bTest.LandsWhereOrdinaryCaseUnchanged;
begin
  var Txt: string:= LandsWhere('clientnormal', 'serverplain', 'LwFx.TmcZZTable.NAME');
  Assert.IsFalse(Txt.Contains('ERegularExpressionError'), 'ordinary input does not raise: ' + Txt.Trim);
  Assert.IsTrue(Txt.Contains('SvFx.TDataService_ZZTABLE_SERVER.Save'), 'the server write path is found: ' + Txt.Trim);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixRegex25bTest);

end.
