unit DLT.V171g41g46.G46;

/// <summary>Twin of run_v156_G46.ps1 (lane G46, 1.56): `ask change-coupling` (G-46) on a scratch git repository AND a scratch hg repository built from
/// tests\fixtures\v156\G46 (UA UB UC UD UF). History c1..c8 (dates 2026-01-01 .. 2026-02-08; c7 modifies UA, renames UF to UG and deletes UD; c8 touches UA UB plus
/// 45 text files, a mechanical commit that is skipped) and, for the positive control, c9 (UA UB). Pair tables hand-computed in the runner: since c1 with
/// --min-support 2 one pair AB w 0.75; --min-support 1 four pairs; the whole history AB 0.80, BC 0.57, AC 0.44. POSITIVE CONTROLS: PC-1 one more AB commit
/// raises exactly AB (co 4, supports 6/4, w 0.80); PC-2 the pair comparer rejects the table with one weight changed.</summary>
/// <remarks>All 22 checks of the runner's GREEN run (11 per tool), one test case each (the ids are the runner's messages; the PC-2 id of the hg pass carries an
/// "(hg)" suffix because a registry id must be unique). The runner's -ExpectRed mode (BASE engine refuses the question) is not part of the battery run and is not
/// ported. Needs git and hg on PATH; the repositories live in a scratch folder that is dropped at the end of the fixture. Spawned engine. Category v171g41g46.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_G46.ps1 twin.</summary>
  [TestFixture]
  [Category('v171g41g46')]
  TDLTV171g46Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V156G46Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Math,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CBulkFiles = 45;
  CFourPairs = 4;
  CWholeCommits = 7;
  CCountedCommits = 6;
  CExcluded = 1;
  CGone = 2;
  CUnits = 4;
  /// <summary>Commit day of c1..c9 (the runner's days table).</summary>
  CDays: array[1..9] of string = ('2026-01-01', '2026-02-01', '2026-02-02', '2026-02-03', '2026-02-04', '2026-02-05', '2026-02-06', '2026-02-07', '2026-02-08');

type
  /// <summary>The answer of one `ask change-coupling` call.</summary>
  TAsk = record
    Code: Integer;
    Text: string;
    Pairs: TArray<string>;
    HasMeta: Boolean;
    Commits: Integer;
    Excluded: Integer;
    Gone: Integer;
    Unindexed: Integer;
    Units: Integer;
    PairsAll: Integer;
    Vcs: string;
  end;

/// <summary>The runner's Run-Tool: runs git / hg in a folder; a non-zero exit is an error.</summary>
function RunTool(const pDir, pTool: string; const pArgs: array of string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(pTool + '.exe', pArgs, pDir, CTimeoutMs);  // SearchPath needs the extension
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create(pTool + ' failed in ' + pDir + ': ' + R.Both);
  Result:= R.StdOut.Trim;
end;

function CommitDay(const pName: string): string;
begin
  Result:= CDays[StrToInt(pName.Substring(1))];
end;

/// <summary>The runner's Commit-All: adds everything and commits with the fixed day; returns the revision id.</summary>
function CommitAll(const pTool, pWc, pName: string): string;
begin
  var Day: string:= CommitDay(pName);
  if pTool = 'git' then
  begin
    RunTool(pWc, 'git', ['add', '-A', '--', '.']);
    var Stamp: string:= Day + 'T12:00:00';
    Winapi.Windows.SetEnvironmentVariable('GIT_AUTHOR_DATE', PChar(Stamp));
    Winapi.Windows.SetEnvironmentVariable('GIT_COMMITTER_DATE', PChar(Stamp));
    try
      RunTool(pWc, 'git', ['commit', '-q', '-m', pName]);
    finally
      Winapi.Windows.SetEnvironmentVariable('GIT_AUTHOR_DATE', nil);
      Winapi.Windows.SetEnvironmentVariable('GIT_COMMITTER_DATE', nil);
    end;
    Result:= RunTool(pWc, 'git', ['rev-parse', 'HEAD']);
  end
  else
  begin
    RunTool(pWc, 'hg', ['addremove', '-q']);
    RunTool(pWc, 'hg', ['commit', '-q', '-u', 'g46', '-d', Day + ' 12:00', '-m', pName]);
    Result:= RunTool(pWc, 'hg', ['log', '-r', '.', '--template', '{node}']);
  end;
end;

/// <summary>The runner's Touch: appends a tag comment to each unit file.</summary>
procedure Touch(const pWc: string; const pUnits: array of string; const pTag: string);
begin
  for var U: string in pUnits do
  begin
    var F: string:= TPath.Combine(pWc, U + '.pas');
    TFile.WriteAllText(F, TFile.ReadAllText(F, TEncoding.ASCII) + '{ ' + pTag + ' }'#13#10, TEncoding.ASCII);
  end;
end;

/// <summary>The runner's Build-History: copies the fixture, inits the repository and makes c1..c8 (and c9 when asked); returns the revision ids by name.</summary>
function BuildHistory(const pTool, pWc: string; pWithC9: Boolean; out pIds: TArray<string>): Boolean;
begin
  TDirectory.CreateDirectory(pWc);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\v156\G46'), '*.pas') do
    TFile.Copy(F, TPath.Combine(pWc, ExtractFileName(F)), True);
  if pTool = 'git' then
  begin
    RunTool(pWc, 'git', ['init', '-q']);
    RunTool(pWc, 'git', ['config', 'user.name', 'g46']);
    RunTool(pWc, 'git', ['config', 'user.email', 'g46@example.invalid']);
    RunTool(pWc, 'git', ['config', 'core.autocrlf', 'false']);
    RunTool(pWc, 'git', ['config', 'commit.gpgsign', 'false']);
  end
  else
    RunTool(pWc, 'hg', ['init']);
  pIds:= nil;
  pIds:= pIds + [CommitAll(pTool, pWc, 'c1')];
  Touch(pWc, ['UA', 'UB'], 'c2');
  pIds:= pIds + [CommitAll(pTool, pWc, 'c2')];
  Touch(pWc, ['UA', 'UB'], 'c3');
  pIds:= pIds + [CommitAll(pTool, pWc, 'c3')];
  Touch(pWc, ['UA', 'UB', 'UC'], 'c4');
  pIds:= pIds + [CommitAll(pTool, pWc, 'c4')];
  Touch(pWc, ['UC', 'UD'], 'c5');
  pIds:= pIds + [CommitAll(pTool, pWc, 'c5')];
  Touch(pWc, ['UA'], 'c6');
  pIds:= pIds + [CommitAll(pTool, pWc, 'c6')];
  Touch(pWc, ['UA'], 'c7');
  TFile.Delete(TPath.Combine(pWc, 'UD.pas'));
  var Uf: string:= TFile.ReadAllText(TPath.Combine(pWc, 'UF.pas'), TEncoding.ASCII).Replace('unit UF;', 'unit UG;').Replace('ProcF', 'ProcG');
  TFile.Delete(TPath.Combine(pWc, 'UF.pas'));
  TFile.WriteAllText(TPath.Combine(pWc, 'UG.pas'), Uf, TEncoding.ASCII);
  pIds:= pIds + [CommitAll(pTool, pWc, 'c7')];
  Touch(pWc, ['UA', 'UB'], 'c8');
  var Bulk: string:= TPath.Combine(pWc, 'bulk');
  TDirectory.CreateDirectory(Bulk);
  for var I: Integer:= 1 to CBulkFiles do
    TFile.WriteAllText(TPath.Combine(Bulk, Format('f%.2d.txt', [I])), 'x' + IntToStr(I) + #13#10, TEncoding.ASCII);
  pIds:= pIds + [CommitAll(pTool, pWc, 'c8')];
  if pWithC9 then
  begin
    Touch(pWc, ['UA', 'UB'], 'c9');
    pIds:= pIds + [CommitAll(pTool, pWc, 'c9')];
  end;
  Result:= True;
end;

/// <summary>Newest file under a folder whose name matches a mask ('' when none).</summary>
function Newest(const pOut, pMask: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pOut) then
    Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pOut, pMask, TSearchOption.soAllDirectories) do
    if (Result = '') or (TFile.GetLastWriteTime(F) >= Best) then
    begin
      Result:= F;
      Best:= TFile.GetLastWriteTime(F);
    end;
end;

/// <summary>Splits one CSV line (quoted fields, doubled quotes) into its fields.</summary>
function CsvFields(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Cur: TStringBuilder:= TStringBuilder.Create;
  try
    var InQ: Boolean:= False;
    var I: Integer:= 1;
    while I <= Length(pLine) do
    begin
      var C: Char:= pLine[I];
      if InQ then
      begin
        if (C = '"') and (I < Length(pLine)) and (pLine[I + 1] = '"') then
        begin
          Cur.Append('"');
          Inc(I);
        end
        else if C = '"' then
          InQ:= False
        else
          Cur.Append(C);
      end
      else if C = '"' then
        InQ:= True
      else if C = ',' then
      begin
        Result:= Result + [Cur.ToString];
        Cur.Clear;
      end
      else
        Cur.Append(C);
      Inc(I);
    end;
    Result:= Result + [Cur.ToString];
  finally
    Cur.Free;
  end;
end;

function ColIndex(const pHead: TArray<string>; const pName: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pHead) do
    if SameText(pHead[I], pName) then
      Exit(I);
end;

function Cell(const pRow: TArray<string>; pIdx: Integer): string;
begin
  Result:= '';
  if InRange(pIdx, 0, High(pRow)) then
    Result:= pRow[pIdx];
end;

function EmInt(pE: TJSONObject; const pKey: string): Integer;
begin
  Result:= -1;
  if (pE <> nil) and (pE.GetValue(pKey) <> nil) then
    Result:= StrToIntDef(pE.GetValue(pKey).Value, -1);
end;

/// <summary>The runner's Ask-Pairs: one `ask change-coupling` call, its pair rows as text and its meta emitter block.</summary>
function AskPairs(pFx: TC4Fx; const pDb, pOut: string; const pExtra: array of string): TAsk;
begin
  if TDirectory.Exists(pOut) then
    TDirectory.Delete(pOut, True);
  var A: TArray<string>:= ['ask', 'change-coupling', '--target', 'project', '--db', pDb, '--plain', '--out-root', pOut];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, A, pFx.Work, CTimeoutMs);
  Result.Code:= R.ExitCode;
  Result.Text:= R.Both;
  Result.Pairs:= nil;
  Result.HasMeta:= False;
  Result.Commits:= -1;
  Result.Excluded:= -1;
  Result.Gone:= -1;
  Result.Unindexed:= -1;
  Result.Units:= -1;
  Result.PairsAll:= -1;
  Result.Vcs:= '';
  var Csv: string:= Newest(pOut, 'change_coupling_pairs.csv');
  if Csv <> '' then
  begin
    var Ls: TArray<string>:= TFile.ReadAllLines(Csv);
    if Length(Ls) > 0 then
    begin
      var H: TArray<string>:= CsvFields(Ls[0]);
      for var I: Integer:= 1 to High(Ls) do
        if Ls[I].Trim <> '' then
        begin
          var F: TArray<string>:= CsvFields(Ls[I]);
          Result.Pairs:= Result.Pairs + [Format('%s-%s co=%s sA=%s sB=%s w=%s', [Cell(F, ColIndex(H, 'unit_a')), Cell(F, ColIndex(H, 'unit_b')),
            Cell(F, ColIndex(H, 'co_changes')), Cell(F, ColIndex(H, 'support_a')), Cell(F, ColIndex(H, 'support_b')), Cell(F, ColIndex(H, 'weight'))])];
        end;
    end;
  end;
  var M: string:= Newest(pOut, 'meta.json');
  if M <> '' then
  begin
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M));
    try
      if Doc <> nil then
      begin
        var Em: TJSONObject:= Doc.FindValue('emitter') as TJSONObject;
        if Em <> nil then
        begin
          Result.HasMeta:= True;
          Result.Commits:= EmInt(Em, 'Commits');
          Result.Excluded:= EmInt(Em, 'Excluded');
          Result.Gone:= EmInt(Em, 'Gone');
          Result.Unindexed:= EmInt(Em, 'Unindexed');
          Result.Units:= EmInt(Em, 'Units');
          Result.PairsAll:= EmInt(Em, 'PairsAll');
          if Em.GetValue('Vcs') <> nil then
            Result.Vcs:= Em.GetValue('Vcs').Value;
        end;
      end;
    finally
      Doc.Free;
    end;
  end;
end;

/// <summary>The runner's Same-List: the lists joined with ';' compare equal, case-sensitive.</summary>
function SameList(const pA, pB: TArray<string>): Boolean;
begin
  Result:= string.Join(';', pA) = string.Join(';', pB);
end;

/// <summary>The runner's meta check: Commits 6, Excluded 1, Gone 2, Unindexed 0, Units 4 and the Vcs name of the tool.</summary>
function MetaOk(const pA: TAsk; const pTool: string): Boolean;
begin
  var Counts: Boolean:= (pA.Commits = CCountedCommits) and (pA.Excluded = CExcluded) and (pA.Gone = CGone);
  Result:= pA.HasMeta and Counts and (pA.Unindexed = 0) and (pA.Units = CUnits) and SameText(pA.Vcs, pTool);
end;

function ListText(const pA: TArray<string>): string;
begin
  Result:= string.Join(' | ', pA);
end;

procedure TDLTV171g46Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v171g46');
  try
    for var Tool: string in ['git', 'hg'] do
    begin
      var Root: string:= Fx.P(Tool);
      var Wc: string:= TPath.Combine(Root, 'repo');
      var Ids: TArray<string>;
      BuildHistory(Tool, Wc, False, Ids);
      var Db: string:= TPath.Combine(Root, 'g46.sqlite');
      var Ix: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', Wc, '--db', Db], Fx.Work, CTimeoutMs);
      FRec.Add(Tool + ' index', Ix.ExitCode = 0, Ix.Both);

      var Want2: TArray<string>:= ['UA-UB co=3 sA=5 sB=3 w=0.75'];
      var Want1: TArray<string>:= ['UA-UB co=3 sA=5 sB=3 w=0.75', 'UB-UC co=1 sA=3 sB=2 w=0.40', 'UA-UG co=1 sA=5 sB=1 w=0.33', 'UA-UC co=1 sA=5 sB=2 w=0.29'];
      var WantAll: TArray<string>:= ['UA-UB co=4 sA=6 sB=4 w=0.80', 'UB-UC co=2 sA=4 sB=3 w=0.57', 'UA-UC co=2 sA=6 sB=3 w=0.44'];

      var A: TAsk:= AskPairs(Fx, Db, TPath.Combine(Root, 'o1'), ['--since', Ids[0]]);
      FRec.Add(Tool + ' since rev, min-support 2: one pair AB w 0.75', SameList(A.Pairs, Want2) and (A.Code = 0), ListText(A.Pairs) + ' ' + A.Text);
      FRec.Add(Tool + ' meta: Commits 6, Excluded 1, Gone 2, Unindexed 0, Units 4, Vcs', MetaOk(A, Tool),
        Format('commits=%d excluded=%d gone=%d unindexed=%d units=%d vcs=%s', [A.Commits, A.Excluded, A.Gone, A.Unindexed, A.Units, A.Vcs]));
      A:= AskPairs(Fx, Db, TPath.Combine(Root, 'o2'), ['--since', '2026-01-15']);
      FRec.Add(Tool + ' since date 2026-01-15 equals since rev', SameList(A.Pairs, Want2), ListText(A.Pairs));
      A:= AskPairs(Fx, Db, TPath.Combine(Root, 'o3'), ['--since', Ids[0], '--min-support', '1']);
      FRec.Add(Tool + ' min-support 1: four pairs in weight order', SameList(A.Pairs, Want1) and (A.PairsAll = CFourPairs), ListText(A.Pairs));
      A:= AskPairs(Fx, Db, TPath.Combine(Root, 'o4'), ['--since', Ids[0], '--min-support', '1', '--cap', '2']);
      FRec.Add(Tool + ' cap 2 lists the two heaviest', SameList(A.Pairs, [Want1[0], Want1[1]]) and (A.PairsAll = CFourPairs), ListText(A.Pairs));
      A:= AskPairs(Fx, Db, TPath.Combine(Root, 'o5'), []);
      FRec.Add(Tool + ' whole history: AB 0.80, BC 0.57, AC 0.44, 7 commits', SameList(A.Pairs, WantAll) and (A.Commits = CWholeCommits), ListText(A.Pairs) + ' ' + A.Text);
      FRec.Add('PC-2 the pair comparer rejects one weight changed' + (if Tool = 'hg' then ' (hg)' else ''),
        not SameList(A.Pairs, ['UA-UB co=4 sA=6 sB=4 w=0.81', WantAll[1], WantAll[2]]));
      A:= AskPairs(Fx, Db, TPath.Combine(Root, 'o6'), ['--since', 'no-such-revision-g46']);
      FRec.Add(Tool + ' unknown revision is refused with a reason', (A.Code <> 0) and A.Text.Contains('unknown revision'), 'exit=' + IntToStr(A.Code) + ' ' + A.Text);
      A:= AskPairs(Fx, Db, TPath.Combine(Root, 'o7'), ['--min-support', '0']);
      FRec.Add(Tool + ' --min-support 0 is refused', A.Code <> 0, A.Text);

      // POSITIVE CONTROL: one more commit raises exactly the AB weight
      var Root2: string:= Fx.P(Tool + '-pc');
      var Wc2: string:= TPath.Combine(Root2, 'repo');
      var Ids2: TArray<string>;
      BuildHistory(Tool, Wc2, True, Ids2);
      var Db2: string:= TPath.Combine(Root2, 'g46.sqlite');
      TDLProcess.Run(TT3.Exe, ['index', Wc2, '--db', Db2], Fx.Work, CTimeoutMs);
      A:= AskPairs(Fx, Db2, TPath.Combine(Root2, 'o1'), ['--since', Ids2[0]]);
      FRec.Add('PC-1 ' + Tool + ' one more AB commit: co 4, supports 6/4, w 0.80 (was 0.75)', SameList(A.Pairs, ['UA-UB co=4 sA=6 sB=4 w=0.80']), ListText(A.Pairs));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV171g46Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV171g46Test.T1V156G46Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V156G46Check', [
    'git index',
    'git since rev, min-support 2: one pair AB w 0.75',
    'git meta: Commits 6, Excluded 1, Gone 2, Unindexed 0, Units 4, Vcs',
    'git since date 2026-01-15 equals since rev',
    'git min-support 1: four pairs in weight order',
    'git cap 2 lists the two heaviest',
    'git whole history: AB 0.80, BC 0.57, AC 0.44, 7 commits',
    'PC-2 the pair comparer rejects one weight changed',
    'git unknown revision is refused with a reason',
    'git --min-support 0 is refused',
    'PC-1 git one more AB commit: co 4, supports 6/4, w 0.80 (was 0.75)',
    'hg index',
    'hg since rev, min-support 2: one pair AB w 0.75',
    'hg meta: Commits 6, Excluded 1, Gone 2, Unindexed 0, Units 4, Vcs',
    'hg since date 2026-01-15 equals since rev',
    'hg min-support 1: four pairs in weight order',
    'hg cap 2 lists the two heaviest',
    'hg whole history: AB 0.80, BC 0.57, AC 0.44, 7 commits',
    'PC-2 the pair comparer rejects one weight changed (hg)',
    'hg unknown revision is refused with a reason',
    'hg --min-support 0 is refused',
    'PC-1 hg one more AB commit: co 4, supports 6/4, w 0.80 (was 0.75)']);
  TDUnitX.RegisterTestFixture(TDLTV171g46Test);

end.
