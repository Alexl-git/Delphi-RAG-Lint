unit DLT.UnitLists;

/// <summary>Which repository units a program or package reaches and does not list, and the generator that lists them.</summary>
/// <remarks>Used by the guard of area v280testprojects and by "DLBattery.exe unit-lists", so both see the same result.
/// A program is a tracked .dpr / .dpk outside fixture data (folders fixtures, areas, tests\lint, tests\lint-project,
/// tests\lint-claims). Reached = the closure of all uses / contains clauses (interface and implementation, include files
/// followed, every conditional branch counted). A reached unit whose .pas is tracked must be named by the program source
/// and, when the .dproj of the same name lists units (DCCReference), by the .dproj too.
/// tests\dltester\areas\v280testprojects\UNITS-ALLOW.tsv holds the exceptions with a reason.
/// RTL only; the caller passes the tracked files.</remarks>

interface

uses
  System.Generics.Collections;

const
  /// <summary>Repository path of the exception list.</summary>
  DL_UNITS_ALLOW = 'tests\dltester\areas\v280testprojects\UNITS-ALLOW.tsv';
  /// <summary>The git pathspecs whose tracked files the callers pass in; a generated unit can end in .PAS.</summary>
  DL_UNITS_SPECS: array[0..2] of string = (':(icase)*.pas', ':(icase)*.dpr', ':(icase)*.dpk');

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

  /// <summary>One line of the exception list.</summary>
  TULAllow = record
    /// <summary>Repository path of the program.</summary>
    &Program: string;
    /// <summary>Repository path of the unit; a trailing * matches a prefix.</summary>
    Pattern: string;
    /// <summary>Why the unit is not listed.</summary>
    Reason: string;
  end;

  /// <summary>Findings, exceptions and the generator; stateless class functions.</summary>
  TDLUnitLists = class
  public
    /// <summary>Every unit a program reaches and does not list, exceptions not removed.</summary>
    /// <param name="pRoot">Repository root.</param>
    /// <param name="pFiles">Tracked files of DL_UNITS_SPECS, repository paths with forward slashes.</param>
    /// <param name="pPrograms">Out: how many programs and packages were seen.</param>
    class function Findings(const pRoot: string; const pFiles: TArray<string>; out pPrograms: Integer): TArray<TULFinding>; static;
    /// <summary>The findings of one program.</summary>
    /// <param name="pRoot">Repository root.</param>
    /// <param name="pFiles">The units that exist, repository paths.</param>
    /// <param name="pProgram">The program, repository path.</param>
    class function Missing(const pRoot: string; const pFiles: TArray<string>; const pProgram: string): TArray<TULFinding>; static;
    /// <summary>The exception list of a checkout; empty without the file.</summary>
    class function Allowed(const pRoot: string): TArray<TULAllow>; static;
    /// <summary>True when the exception line covers the finding.</summary>
    class function Excuses(const pAllow: TULAllow; const pFinding: TULFinding): Boolean; static;
    /// <summary>The findings no exception covers.</summary>
    class function Open(const pRoot: string; const pFiles: TArray<string>): TArray<TULFinding>; static;
    /// <summary>Writes the entries of all open findings into the .dpr / .dpk and .dproj files.</summary>
    /// <param name="pRoot">Repository root.</param>
    /// <param name="pFiles">Tracked files of DL_UNITS_SPECS.</param>
    /// <param name="pFailed">Out: "program TAB list TAB why" for every list that could not be written.</param>
    /// <returns>Entries written.</returns>
    /// <remarks>Idempotent: a listed unit is no finding. Only appends (behind the last entry of the clause, behind the
    /// last DCCReference), so the initialization order of the units already listed stays. All other bytes are kept.</remarks>
    class function Apply(const pRoot: string; const pFiles: TArray<string>; out pFailed: TArray<string>): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Defaults,
  System.RegularExpressions;

const
  CP_LATIN1 = 28591;
  MAX_INCLUDE_DEPTH = 4;
  // which of several units of one name is meant: the higher rank wins
  RANK_FIXTURE = 0;
  RANK_OTHER = 1;
  RANK_SOURCE = 2;
  RANK_BESIDE_PROGRAM = 3;
  RANK_BESIDE_USER = 4;

type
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
  if (pDepth > MAX_INCLUDE_DEPTH) or not TFile.Exists(Full) then Exit;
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

{ The file a name means: beside the referring unit, beside the program (for a demo also in the folders below it), under src, else the first outside fixture
  data and demos. }
function TUnitGraph.Pick(const pName, pFromDir, pProgramDir: string): string;
begin
  Result:= '';
  var List: TArray<string>;
  if not FByName.TryGetValue(pName, List) then Exit;
  var Best: Integer:= RANK_FIXTURE;
  for var F: string in List do
  begin
    var Rank: Integer:= RANK_OTHER;
    if DirOf(F) = pFromDir then Rank:= RANK_BESIDE_USER
    else if DirOf(F) = pProgramDir then Rank:= RANK_BESIDE_PROGRAM
    else if pProgramDir.StartsWith('demos/', True) and F.StartsWith(pProgramDir, True) then Rank:= RANK_BESIDE_PROGRAM
    else if IsFixtureData(F) or F.StartsWith('demos/', True) then Rank:= RANK_FIXTURE
    else if F.StartsWith('src/', True) then Rank:= RANK_SOURCE;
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

function IsProgram(const pPath: string): Boolean;
begin
  var P: string:= pPath.ToLower;
  Result:= (P.EndsWith('.dpr') or P.EndsWith('.dpk')) and not IsFixtureData(pPath);
end;

class function TDLUnitLists.Findings(const pRoot: string; const pFiles: TArray<string>; out pPrograms: Integer): TArray<TULFinding>;
begin
  Result:= nil;
  pPrograms:= 0;
  var Graph: TUnitGraph:= TUnitGraph.Create(ExcludeTrailingPathDelimiter(pRoot), pFiles);
  try
    for var F: string in pFiles do
      if IsProgram(F) then
      begin
        Inc(pPrograms);
        Result:= Result + Graph.Missing(F);
      end;
  finally
    Graph.Free;
  end;
end;

class function TDLUnitLists.Allowed(const pRoot: string): TArray<TULAllow>;
begin
  Result:= nil;
  var Name: string:= TPath.Combine(pRoot, DL_UNITS_ALLOW);
  if not TFile.Exists(Name) then Exit;
  for var Line: string in TFile.ReadAllLines(Name, TEncoding.ASCII) do
    if (Line.Trim <> '') and not Line.StartsWith('#') then
    begin
      var Parts: TArray<string>:= (Line + #9#9).Split([#9]);
      var A: TULAllow;
      A.&Program:= Parts[0].Trim;
      A.Pattern:= Parts[1].Trim;
      A.Reason:= Parts[2].Trim;
      Result:= Result + [A];
    end;
end;

{ A pattern is a repository path; a trailing * matches every path that starts with it. }
class function TDLUnitLists.Excuses(const pAllow: TULAllow; const pFinding: TULFinding): Boolean;
begin
  Result:= SameText(pAllow.&Program, pFinding.&Program);
  if not Result then Exit;
  Result:= if pAllow.Pattern.EndsWith('*') then pFinding.UnitFile.StartsWith(pAllow.Pattern.TrimRight(['*']), True) else SameText(pFinding.UnitFile, pAllow.Pattern);
end;

class function TDLUnitLists.Missing(const pRoot: string; const pFiles: TArray<string>; const pProgram: string): TArray<TULFinding>;
begin
  var Graph: TUnitGraph:= TUnitGraph.Create(pRoot, pFiles);
  try
    Result:= Graph.Missing(pProgram);
  finally
    Graph.Free;
  end;
end;

class function TDLUnitLists.Open(const pRoot: string; const pFiles: TArray<string>): TArray<TULFinding>;
begin
  Result:= nil;
  var Programs: Integer;
  var List: TArray<TULAllow>:= Allowed(pRoot);
  for var F: TULFinding in Findings(pRoot, pFiles, Programs) do
  begin
    var Ok: Boolean:= False;
    for var A: TULAllow in List do Ok:= Ok or Excuses(A, F);
    if not Ok then Result:= Result + [F];
  end;
end;

{ The name in the "unit X;" line, else the file name. }
function DeclaredName(const pText, pFile: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '^\s*unit\s+([A-Za-z_][\w.]*)', [roMultiLine, roIgnoreCase]);
  Result:= if M.Success then M.Groups[1].Value else ChangeFileExt(ExtractFileName(pFile), '');
end;

{ Appends entries to the uses / contains clause; False when the text has none. }
function AddToClause(var pText: string; pPackage: Boolean; const pEntries: TArray<string>): Boolean;
begin
  var Keyword: string:= if pPackage then 'contains' else 'uses';
  var InClause: Boolean:= False;
  for var M: TMatch in TRegEx.Matches(pText, '\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*|''[^''\r\n]*''|[A-Za-z_&][\w.]*|\S') do
  begin
    var S: string:= M.Value;
    if not InClause then
    begin
      InClause:= SameText(S, Keyword);
      Continue;
    end;
    // in front of the ';', so behind a closing $ENDIF; a // comment cannot stand before a ';' on the same line
    if S = ';' then
    begin
      pText:= pText.Insert(M.Index - 1, ',' + sLineBreak + '  ' + string.Join(',' + sLineBreak + '  ', pEntries));
      Exit(True);
    end;
  end;
  Result:= False;
end;

{ Appends DCCReference lines behind the last one; False when the project has none. }
function AddToProject(var pText: string; const pPaths: TArray<string>): Boolean;
begin
  var All: TMatchCollection:= TRegEx.Matches(pText, '([ \t]*)<DCCReference\s+Include="[^"]+"\s*(?:/>|>[\s\S]*?</DCCReference>)');
  Result:= All.Count > 0;
  if not Result then Exit;
  var Last: TMatch:= All[All.Count - 1];
  var Added: TArray<string>:= nil;
  for var P: string in pPaths do Added:= Added + [sLineBreak + Last.Groups[1].Value + '<DCCReference Include="' + P + '"/>'];
  pText:= pText.Insert(Last.Index - 1 + Last.Length, string.Join('', Added));
end;

class function TDLUnitLists.Apply(const pRoot: string; const pFiles: TArray<string>; out pFailed: TArray<string>): Integer;
begin
  Result:= 0;
  pFailed:= nil;
  var Root: string:= IncludeTrailingPathDelimiter(pRoot);
  var Groups: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  // one byte = one char, so every byte of the file that is not touched comes back
  var Latin1: TEncoding:= TEncoding.GetEncoding(CP_LATIN1);
  try
    for var F: TULFinding in Open(pRoot, pFiles) do
    begin
      var Units: TArray<string>:= nil;
      Groups.TryGetValue(F.&Program + #9 + F.Where, Units);
      Groups.AddOrSetValue(F.&Program + #9 + F.Where, Units + [F.UnitFile]);
    end;
    var Keys: TArray<string>:= Groups.Keys.ToArray;
    TArray.Sort<string>(Keys, TIStringComparer.Ordinal);
    for var Key: string in Keys do
    begin
      var Prog: string:= Key.Split([#9])[0];
      var IsProject: Boolean:= Key.Split([#9])[1] = 'dproj';
      var Units: TArray<string>:= Groups[Key];
      TArray.Sort<string>(Units, TIStringComparer.Ordinal);
      var ProgFile: string:= Root + Prog.Replace('/', '\');
      var Paths: TArray<string>:= nil;
      var Entries: TArray<string>:= nil;
      var Declared: TArray<string>:= nil;
      for var U: string in Units do
      begin
        var UnitFull: string:= Root + U.Replace('/', '\');
        var Name: string:= DeclaredName(TFile.ReadAllText(UnitFull, Latin1), UnitFull);
        if MatchText(Name, Declared) then Continue;
        Declared:= Declared + [Name];
        var Rel: string:= ExtractRelativePath(ProgFile, UnitFull);
        Paths:= Paths + [Rel];
        Entries:= Entries + [Name + ' in ''' + Rel + ''''];
      end;
      var Target: string:= if IsProject then ChangeFileExt(ProgFile, '.dproj') else ProgFile;
      var Text: string:= Latin1.GetString(TFile.ReadAllBytes(Target));
      var Done: Boolean:= if IsProject then AddToProject(Text, Paths) else AddToClause(Text, Prog.ToLower.EndsWith('.dpk'), Entries);
      if not Done then
      begin
        pFailed:= pFailed + [Key + #9 + 'no place to add the entries'];
        Continue;
      end;
      TFile.WriteAllBytes(Target, Latin1.GetBytes(Text));
      Inc(Result, Length(Paths));
    end;
  finally
    Latin1.Free;
    Groups.Free;
  end;
end;

end.
