unit DLT.T4fs13.QueryNameLike;

/// <summary>Twin of run_query_name_like.ps1: `query --name-like` does what `--name` cannot (a mid-name substring matches) without changing what `--name` does; --kind narrows (and an empty narrowing is still exit 0), the shortest name comes first, --limit caps and SAYS so only when it truncates, --json carries match_kind=substring, a term under 3 characters warns about the trigram index and still answers, and the match is case-insensitive.</summary>
/// <remarks>Twin of run_query_name_like.ps1. 20 checks as the runner (1:1); the runner's positive-control FATAL exit (the two check-1 asserts failing) ends the twin script at the same point. The runner reads the repo's own self-index (src\cli\_D-RAG, a real DB); the twin indexes a copy of the worktree's src\storage and src\query units plus DRagLint.Doc.Facts and DRagLint.Lint.QueryRules (src\storage declares TSQLiteSymbolStore; the two extra units give the ordering check more than one 'store' class) into a scratch DB instead and never opens a real one. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_name_like.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13QueryNameLikeTest = class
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
    procedure T1NameLikeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs13.Common;

function MatchCount(const pText: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, '(\d+) match\(es\)', [roIgnoreCase]);
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

function NameLengths(const pOut: string): TArray<Integer>;
begin
  Result:= nil;
  for var Line: string in pOut.Replace(#13, '').Split([#10]) do
  begin
    if not TRegEx.IsMatch(Line, '^\s*\S+\s+(\S+)\s+\S', [roIgnoreCase]) then Continue;
    var Tok: TArray<string>:= TRegEx.Split(Line.Trim, '\s+');
    if Length(Tok) < 2 then Continue;
    if TRegEx.IsMatch(Tok[1], '^-+$') or SameText(Tok[1], 'name') then Continue;
    Result:= Result + [Length(Tok[1])];
  end;
end;

function JoinInts(const pA: TArray<Integer>): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pA) do
    Result:= Result + (if I > 0 then ',' else '') + IntToStr(pA[I]);
end;

procedure TDLT4fs13QueryNameLikeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-namelike');
  try
    var Src: string:= Fx.P('nlsrc');
    TDirectory.CreateDirectory(Src);
    for var Sub: string in ['src\storage', 'src\query'] do
      for var F: string in TDirectory.GetFiles(TDLPaths.Repo(Sub), '*.pas') do
        TFile.Copy(F, TPath.Combine(Src, ExtractFileName(F)), True);
    for var Name: string in ['DRagLint.Doc.Facts.pas', 'DRagLint.Lint.QueryRules.pas'] do
      for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src'), Name, TSearchOption.soAllDirectories) do
        TFile.Copy(F, TPath.Combine(Src, Name), True);
    var Db: string:= TT4fDb.Guard(Fx.P('namelike.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db, '--quiet']);
    Assert.AreEqual(0, Idx.ExitCode, 'FATAL: the scratch index did not build: ' + Idx.Both);
    var Q: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['query'];
        A:= A + pArgs + ['--db', Db];
        Result:= TT3.Go(Fx, A);
      end;

    // check 1 -- positive control
    var R: TDLProcResult:= Q(['--name-like', 'store', '--kind', 'class', '--limit', '10']);
    FRec.Add('a kind-filtered search exits 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.StdErr.Trim);
    FRec.Add('it finds our own TSQLiteSymbolStore', TT4s13.RxI(R.StdOut, 'TSQLiteSymbolStore'));
    if (R.ExitCode <> 0) or not TT4s13.RxI(R.StdOut, 'TSQLiteSymbolStore') then Exit;

    // check 2/3 -- the new capability, and the OLD contract left alone
    var Mid: TDLProcResult:= Q(['--name-like', 'qlitesymbol', '--limit', '10']);
    FRec.Add('a mid-name substring matches', (Mid.ExitCode = 0) and TT4s13.RxI(Mid.StdOut, 'TSQLiteSymbolStore'), 'exit ' + IntToStr(Mid.ExitCode));
    var ViaName: TDLProcResult:= Q(['--name', 'qlitesymbol', '--limit', '10']);
    FRec.Add('the SAME term via --name does NOT match (its contract is intact)', not TT4s13.RxI(ViaName.StdOut, 'TSQLiteSymbolStore'),
      'if this fails, --name was silently widened and every existing caller changed');

    // check 4 -- --kind
    var NWide: Integer:= MatchCount(Q(['--name-like', 'store', '--limit', '200']).StdOut);
    var NNarrow: Integer:= MatchCount(Q(['--name-like', 'store', '--kind', 'class', '--limit', '200']).StdOut);
    FRec.Add('both searches reported a count', (NWide >= 0) and (NNarrow >= 0), 'wide=' + IntToStr(NWide) + ' narrow=' + IntToStr(NNarrow));
    FRec.Add('--kind narrows the result set', NNarrow < NWide, 'wide=' + IntToStr(NWide) + ' narrow=' + IntToStr(NNarrow));
    FRec.Add('and narrowing is not emptying', NNarrow > 0, 'narrow=' + IntToStr(NNarrow));
    R:= Q(['--name-like', 'store', '--kind', 'interface,record', '--limit', '5']);
    FRec.Add('a kind filter that matches nothing still exits 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));

    // check 5 -- shortest name first
    var Lens: TArray<Integer>:= NameLengths(Q(['--name-like', 'store', '--kind', 'class,type', '--limit', '20']).StdOut);
    FRec.Add('the ordering check parsed some names', Length(Lens) >= 2, 'parsed ' + IntToStr(Length(Lens)));
    if Length(Lens) >= 2 then
    begin
      var Sorted: Boolean:= True;
      for var I: Integer:= 1 to High(Lens) do
        if Lens[I] < Lens[I - 1] then Sorted:= False;
      FRec.Add('names come back shortest-first', Sorted, 'lengths: ' + JoinInts(Lens));
    end;

    // check 6 -- the cap announces itself, and only when it truncates
    var Cap: TDLProcResult:= Q(['--name-like', 'store', '--limit', '3']);
    FRec.Add('--limit caps the result set', MatchCount(Cap.StdOut) = 3, 'got ' + IntToStr(MatchCount(Cap.StdOut)));  // dl:ok magic-literal@203e -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add('and SAYS so -- a silent cap reads as the whole answer', TT4s13.RxI(Cap.StdOut, 'LIMIT REACHED'));
    var NoCap: TDLProcResult:= Q(['--name-like', 'qlitesymbol', '--limit', '50']);
    FRec.Add('no cap notice when the result fits well inside --limit', not TT4s13.RxI(NoCap.StdOut, 'LIMIT REACHED'));

    // check 7 -- JSON, and the short-term warning
    var J: TDLProcResult:= Q(['--name-like', 'qlitesymbol', '--limit', '5', '--json']);
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(J.StdOut);
    try
      var Valid: Boolean:= (Doc <> nil) and not ((Doc is TJSONArray) and (TJSONArray(Doc).Count = 0));
      FRec.Add('stdout is valid JSON (the banner is on stderr)', Valid, J.StdOut);
      FRec.Add('and it carries the match', Valid and TT4s13.RxI(J.StdOut, 'TSQLiteSymbolStore'));
      var Kind: string:= '<none>';
      if Valid then
      begin
        var First: TJSONValue:= if Doc is TJSONArray then TJSONArray(Doc).Items[0] else Doc;
        if (First is TJSONObject) and (TJSONObject(First).GetValue('match_kind') <> nil) then  // dl:ok ifthen-to-if-expression@99ac -- REVIEWED 2026-12-09 DTEST4F: two-branch assignment mirrors the runner's if/else; behaviour identical
          Kind:= TJSONObject(First).GetValue('match_kind').Value
        else
          Kind:= '';
      end;
      FRec.Add('rows are labelled match_kind=substring, NOT exact', Valid and SameText(Kind, 'substring'), 'got: ' + Kind);
    finally
      Doc.Free;
    end;
    var Short: TDLProcResult:= Q(['--name-like', 'cx', '--limit', '2']);
    FRec.Add('a term under 3 chars warns that it cannot use the trigram index', TT4s13.RxI(Short.StdErr, 'shorter than 3 characters'), Short.StdErr.Trim);
    FRec.Add('and it still answers rather than refusing', Short.ExitCode = 0, 'exit ' + IntToStr(Short.ExitCode));

    // check 8 -- case insensitivity
    var NLower: Integer:= MatchCount(Q(['--name-like', 'qlitesymbol', '--limit', '20']).StdOut);
    var NUpper: Integer:= MatchCount(Q(['--name-like', 'QLITESYMBOL', '--limit', '20']).StdOut);
    FRec.Add('upper and lower case give the same result count', NLower = NUpper, 'lower=' + IntToStr(NLower) + ' upper=' + IntToStr(NUpper));
    FRec.Add('and that count is not zero (the comparison must not be vacuous)', NLower > 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13QueryNameLikeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13QueryNameLikeTest.T1NameLikeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NameLikeCheck', ['a kind-filtered search exits 0', 'it finds our own TSQLiteSymbolStore', 'a mid-name substring matches',
    'the SAME term via --name does NOT match (its contract is intact)', 'both searches reported a count', '--kind narrows the result set',
    'and narrowing is not emptying', 'a kind filter that matches nothing still exits 0', 'the ordering check parsed some names', 'names come back shortest-first',
    '--limit caps the result set', 'and SAYS so -- a silent cap reads as the whole answer', 'no cap notice when the result fits well inside --limit',
    'stdout is valid JSON (the banner is on stderr)', 'and it carries the match', 'rows are labelled match_kind=substring, NOT exact',
    'a term under 3 chars warns that it cannot use the trigram index', 'and it still answers rather than refusing',
    'upper and lower case give the same result count', 'and that count is not zero (the comparison must not be vacuous)']);
  TDUnitX.RegisterTestFixture(TDLT4fs13QueryNameLikeTest);

end.
