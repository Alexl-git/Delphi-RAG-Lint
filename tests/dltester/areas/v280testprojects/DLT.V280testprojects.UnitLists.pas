unit DLT.V280testprojects.UnitLists;

/// <summary>Guard: every program and package of the repository lists every repository unit it reaches through uses.</summary>
/// <remarks>A program is a tracked .dpr / .dpk outside fixture data (folders fixtures, areas, tests\lint, tests\lint-project, tests\lint-claims).
/// Reached = the closure of all uses / contains clauses (interface and implementation, include files followed, every
/// conditional branch counted). A reached unit whose .pas is tracked here must be named by the program source itself and,
/// when the .dproj of the same name lists units (DCCReference), by the .dproj too. UNITS-ALLOW.tsv in this area holds the
/// exceptions with a reason. Text only, nothing is compiled. Category v280testprojects.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>One unit a program reaches and does not list.</summary>
  TULFinding = record
    /// <summary>Repository path of the program, forward slashes.</summary>
    &Program: string;
    /// <summary>"dpr" or "dproj": the list that lacks the unit.</summary>
    Where: string;
    /// <summary>Repository path of the missing unit, forward slashes.</summary>
    UnitFile: string;
  end;

  /// <summary>The unit-list guard.</summary>
  [TestFixture]
  [Category('v280testprojects')]
  TDLTV280UnitLists = class
  public
    /// <summary>The discovery sees the programs; a filter that matched nothing would make the other tests empty.</summary>
    [Test] procedure DiscoveryFindsThePrograms;
    /// <summary>No program reaches a repository unit that it does not list, apart from the listed exceptions.</summary>
    [Test] procedure EveryReachedUnitIsListed;
    /// <summary>Every exception line has a reason and still excuses something.</summary>
    [Test] procedure EveryExceptionIsStillNeeded;
    /// <summary>Negative control: a planted unit missing from the .dpr and one missing from the .dproj are reported.</summary>
    [Test] procedure APlantedMissingUnitIsReported;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  ALLOW_FILE = 'tests\dltester\areas\v280testprojects\UNITS-ALLOW.tsv';
  MIN_PROGRAMS = 100;

type
  TAllow = record
    &Program: string;
    Pattern: string;
    Reason: string;
  end;

  { The uses closure over one set of files. Keys and paths are repository paths with forward slashes. }
  TUnitGraph = class
  strict private
    FRoot: string;
    FByName: TDictionary<string, TArray<string>>;
    FUses: TDictionary<string, TArray<string>>;
    procedure Scan(const pRel: string; pNames: TList<string>; pDepth: Integer);
    procedure Include(const pFull, pDirective: string; pInClause: Boolean; pNames: TList<string>; pDepth: Integer);
    function UsesOf(const pRel: string): TArray<string>;
    function Pick(const pName, pFromDir, pProgramDir: string): string;
  public
    constructor Create(const pRoot: string; const pFiles: TArray<string>);
    destructor Destroy; override;
    function Missing(const pProgram: string): TArray<TULFinding>;
  end;

function IsFixtureData(const pPath: string): Boolean;
begin
  var P: string:= '/' + pPath.ToLower;
  Result:= P.Contains('/fixtures/') or P.Contains('/areas/') or P.StartsWith('/tests/lint/') or P.StartsWith('/tests/lint-project/') or P.StartsWith('/tests/lint-claims/');
end;

{ The unit name of a .pas path: the file name without its extension, lower case. }
function UnitKey(const pPath: string): string;
begin
  Result:= ChangeFileExt(ExtractFileName(pPath.Replace('/', '\')), '').ToLower;
end;

function DirOf(const pRel: string): string;
begin
  Result:= pRel.Substring(0, pRel.LastIndexOf('/') + 1).ToLower;
end;

constructor TUnitGraph.Create(const pRoot: string; const pFiles: TArray<string>);
begin
  inherited Create;
  FRoot:= pRoot;
  FByName:= TDictionary<string, TArray<string>>.Create;
  FUses:= TDictionary<string, TArray<string>>.Create;
  for var F: string in pFiles do
    if F.ToLower.EndsWith('.pas') then
    begin
      var List: TArray<string>:= nil;
      FByName.TryGetValue(UnitKey(F), List);
      FByName.AddOrSetValue(UnitKey(F), List + [F]);
    end;
end;

destructor TUnitGraph.Destroy;
begin
  FUses.Free;
  FByName.Free;
  inherited;
end;

{ An $I / $INCLUDE directive of the file pFull; inside a uses clause the included text continues the clause. }
procedure TUnitGraph.Include(const pFull, pDirective: string; pInClause: Boolean; pNames: TList<string>; pDepth: Integer);
begin
  var Found: TMatch:= TRegEx.Match(pDirective, '^(?:\{|\(\*)\$(?:I|INCLUDE)\s+''?([^''}*]+?)''?\s*(?:\}|\*\))$', [roIgnoreCase]);
  if not Found.Success then Exit;
  var IncFull: string:= TPath.GetFullPath(TPath.Combine(ExtractFileDir(pFull), Found.Groups[1].Value.Trim));
  if not IncFull.StartsWith(FRoot, True) or not TFile.Exists(IncFull) then Exit;
  if not pInClause then
  begin
    Scan(IncFull.Substring(Length(FRoot)).TrimLeft(['\']).Replace('\', '/'), pNames, pDepth + 1);
    Exit;
  end;
  var Body: string:= TRegEx.Replace(TFile.ReadAllText(IncFull, TEncoding.ANSI), '\{[^}]*\}|//[^\r\n]*|''[^''\r\n]*''|\bin\b', '');
  for var N: TMatch in TRegEx.Matches(Body, '[A-Za-z_][A-Za-z0-9_.]*') do
    pNames.Add(N.Value.ToLower);
end;
{ Appends the names of every uses / contains clause of one file; comments and literals are skipped, includes followed. }
procedure TUnitGraph.Scan(const pRel: string; pNames: TList<string>; pDepth: Integer);
begin
  var Full: string:= TPath.Combine(FRoot, pRel.Replace('/', '\'));
  if (pDepth > 4) or not TFile.Exists(Full) then Exit;
  var Text: string:= TFile.ReadAllText(Full, TEncoding.ANSI);
  var Package_: Boolean:= pRel.ToLower.EndsWith('.dpk');
  var InClause: Boolean:= False;
  var Expect: Boolean:= False;
  // a comment or directive, a literal, a word, any other sign
  for var M: TMatch in TRegEx.Matches(Text, '(\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*)|(''''''\r?\n[\s\S]*?''''''|''[^''\r\n]*'')|([A-Za-z_&][A-Za-z0-9_.]*)|(\S)') do
  begin
    var S: string:= M.Value;
    if (S.StartsWith('{$') or S.StartsWith('(*$')) then
    begin
      Include(Full, S, InClause, pNames, pDepth);
      Continue;
    end;
    // told apart by the first sign: Delphi reports Success for a group that did not take part in the match
    if S.StartsWith('{') or S.StartsWith('(*') or S.StartsWith('//') or S.StartsWith('''') then Continue;
    var IsWord: Boolean:= CharInSet(S.Chars[0], ['A'..'Z', 'a'..'z', '_', '&']);
    if not InClause then
    begin
      InClause:= SameText(S, 'uses') or (Package_ and SameText(S, 'contains'));
      Expect:= InClause;
    end
    else if S = ';' then InClause:= False
    else if S = ',' then Expect:= True
    else if Expect and IsWord then
    begin
      pNames.Add(S.ToLower.TrimLeft(['&']));
      Expect:= False;
    end;
  end;
end;

function TUnitGraph.UsesOf(const pRel: string): TArray<string>;
begin
  if FUses.TryGetValue(pRel, Result) then Exit;
  var Names: TList<string>:= TList<string>.Create;
  try
    Scan(pRel, Names, 0);
    Result:= Names.ToArray;
  finally
    Names.Free;
  end;
  FUses.Add(pRel, Result);
end;

{ The file a name means: beside the referring unit, beside the program, under src, else the first outside fixture data. }
function TUnitGraph.Pick(const pName, pFromDir, pProgramDir: string): string;
begin
  Result:= '';
  var List: TArray<string>;
  if not FByName.TryGetValue(pName, List) then Exit;
  var Best: Integer:= 0;
  for var F: string in List do
  begin
    var Rank: Integer:= 1;
    if DirOf(F) = pFromDir then Rank:= 4
    else if DirOf(F) = pProgramDir then Rank:= 3
    else if IsFixtureData(F) then Rank:= 0
    else if F.StartsWith('src/', True) then Rank:= 2;
    if Rank > Best then
    begin
      Best:= Rank;
      Result:= F;
    end;
  end;
end;

function TUnitGraph.Missing(const pProgram: string): TArray<TULFinding>;
begin
  Result:= nil;
  var Listed: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var InProj: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Queue: TQueue<string>:= TQueue<string>.Create;
  try
    for var Name: string in UsesOf(pProgram) do Listed.AddOrSetValue(Name, True);
    var Proj: string:= ChangeFileExt(TPath.Combine(FRoot, pProgram.Replace('/', '\')), '.dproj');
    if TFile.Exists(Proj) then
      for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(Proj), '<DCCReference\s+Include="([^"]+\.pas)"', [roIgnoreCase]) do
        InProj.AddOrSetValue(UnitKey(M.Groups[1].Value), True);
    Queue.Enqueue(pProgram);
    while Queue.Count > 0 do
    begin
      var From: string:= Queue.Dequeue;
      for var Name: string in UsesOf(From) do
      begin
        var F: string:= Pick(Name, DirOf(From), DirOf(pProgram));
        if (F = '') or Seen.ContainsKey(F) then Continue;
        Seen.Add(F, True);
        Queue.Enqueue(F);
        var Finding: TULFinding;
        Finding.&Program:= pProgram;
        Finding.UnitFile:= F;
        Finding.Where:= 'dpr';
        if not Listed.ContainsKey(Name) then Result:= Result + [Finding];
        Finding.Where:= 'dproj';
        if (InProj.Count > 0) and not InProj.ContainsKey(Name) then Result:= Result + [Finding];
      end;
    end;
  finally
    Queue.Free;
    Seen.Free;
    InProj.Free;
    Listed.Free;
  end;
end;

function Tracked: TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= TDLProcess.Run('git.exe', ['-C', TDLPaths.RepoRoot, 'ls-files', '*.pas', '*.dpr', '*.dpk'], '');
  Assert.AreEqual(0, R.ExitCode, 'git ls-files: ' + R.Both);
  for var Line: string in R.StdOut.Split([#10]) do
    if Line.Trim <> '' then Result:= Result + [Line.Trim];
end;

function IsProgram(const pPath: string): Boolean;
begin
  var P: string:= pPath.ToLower;
  Result:= (P.EndsWith('.dpr') or P.EndsWith('.dpk')) and not IsFixtureData(pPath);
end;

function Findings(out pPrograms: Integer): TArray<TULFinding>;
begin
  Result:= nil;
  pPrograms:= 0;
  var Files: TArray<string>:= Tracked;
  var Graph: TUnitGraph:= TUnitGraph.Create(ExcludeTrailingPathDelimiter(TDLPaths.RepoRoot), Files);
  try
    for var F: string in Files do
      if IsProgram(F) then
      begin
        Inc(pPrograms);
        Result:= Result + Graph.Missing(F);
      end;
  finally
    Graph.Free;
  end;
end;

function Allowed: TArray<TAllow>;
begin
  Result:= nil;
  var Name: string:= TDLPaths.Repo(ALLOW_FILE);
  if not TFile.Exists(Name) then Exit;
  for var Line: string in TFile.ReadAllLines(Name, TEncoding.ASCII) do
    if (Line.Trim <> '') and not Line.StartsWith('#') then
    begin
      var Parts: TArray<string>:= (Line + #9#9).Split([#9]);
      var A: TAllow;
      A.&Program:= Parts[0].Trim;
      A.Pattern:= Parts[1].Trim;
      A.Reason:= Parts[2].Trim;
      Result:= Result + [A];
    end;
end;

{ A pattern is a repository path; a trailing * matches every path that starts with it. }
function Excuses(const pAllow: TAllow; const pFinding: TULFinding): Boolean;
begin
  Result:= SameText(pAllow.&Program, pFinding.&Program);
  if not Result then Exit;
  Result:= if pAllow.Pattern.EndsWith('*') then pFinding.UnitFile.StartsWith(pAllow.Pattern.TrimRight(['*']), True) else SameText(pFinding.UnitFile, pAllow.Pattern);
end;

function Line(const pFinding: TULFinding): string;
begin
  Result:= pFinding.&Program + #9 + pFinding.Where + #9 + pFinding.UnitFile;
end;

procedure TDLTV280UnitLists.DiscoveryFindsThePrograms;
begin
  var Programs: Integer;
  Findings(Programs);
  Assert.IsTrue(Programs >= MIN_PROGRAMS, Format('only %d programs found', [Programs]));
end;

procedure TDLTV280UnitLists.EveryReachedUnitIsListed;
begin
  var Programs: Integer;
  var List: TArray<TAllow>:= Allowed;
  var Bad: TStringList:= TStringList.Create;
  try
    for var F: TULFinding in Findings(Programs) do
    begin
      var Ok: Boolean:= False;
      for var A: TAllow in List do Ok:= Ok or Excuses(A, F);
      if not Ok then Bad.Add(Line(F));
    end;
    // the whole list goes to a file: an assert message is cut in the logs
    var Report: string:= GetEnvironmentVariable('DLTESTER_UNITLISTS_REPORT');
    if Report <> '' then Bad.SaveToFile(Report, TEncoding.ASCII);
    Assert.IsTrue(Bad.Count = 0, Format('%d units used but not listed (add them to the project file, or to %s with a reason):', [Bad.Count, ALLOW_FILE]) +
      sLineBreak + Bad.Text);
  finally
    Bad.Free;
  end;
end;

procedure TDLTV280UnitLists.EveryExceptionIsStillNeeded;
begin
  var Programs: Integer;
  var All: TArray<TULFinding>:= Findings(Programs);
  var Bad: TArray<string>:= nil;
  for var A: TAllow in Allowed do
  begin
    var Used: Boolean:= False;
    for var F: TULFinding in All do Used:= Used or Excuses(A, F);
    if not Used then Bad:= Bad + [A.&Program + ' ' + A.Pattern + ': excuses nothing, remove the line'];
    if A.Reason = '' then Bad:= Bad + [A.&Program + ' ' + A.Pattern + ': no reason'];
  end;
  Assert.IsTrue(Length(Bad) = 0, ALLOW_FILE + ' is out of date: ' + string.Join(sLineBreak, Bad));
end;

procedure TDLTV280UnitLists.APlantedMissingUnitIsReported;
begin
  var Dir: string:= TDLTemp.NewTestDir('v280testprojects', 'unitlists');
  var Put: TProc<string, string>:= procedure(pName, pText: string)
    begin
      TFile.WriteAllText(TPath.Combine(Dir, pName), pText, TEncoding.ASCII);
    end;
  Put('Plant.dpr', 'program Plant; uses System.SysUtils, // NotAUnit,'#13#10'  uA in ''uA.pas'', {$I more.inc} uC; begin end.');
  Put('Plant.dproj', '<Project><ItemGroup><DCCReference Include="uA.pas"/><DCCReference Include="uInc.pas"/></ItemGroup></Project>');
  Put('more.inc', 'uInc in ''uInc.pas'',');
  Put('uA.pas', 'unit uA; interface implementation uses uB; const S = ''uses uStr;''; end.');
  Put('uB.pas', 'unit uB; interface implementation end.');
  Put('uC.pas', 'unit uC; interface implementation end.');
  Put('uInc.pas', 'unit uInc; interface implementation end.');
  Put('uStr.pas', 'unit uStr; interface implementation end.');
  var Graph: TUnitGraph:= TUnitGraph.Create(Dir, ['uA.pas', 'uB.pas', 'uC.pas', 'uInc.pas', 'uStr.pas']);
  try
    var Got: string:= '';
    for var F: TULFinding in Graph.Missing('Plant.dpr') do Got:= Got + F.Where + ':' + F.UnitFile + ' ';
    // uB: used by uA, listed nowhere. uC: in the .dpr only.
    Assert.AreEqual('dproj:uC.pas dpr:uB.pas dproj:uB.pas', Got.Trim);
  finally
    Graph.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280UnitLists);

end.
