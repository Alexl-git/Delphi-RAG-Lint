unit DLT.T2m1.Tsn;

/// <summary>Twin of run_v156_TSN.ps1: every kind of search covers three places: place on query --name, query --text and find-unit, the repository rows, --place, the stderr notes and --quiet (tests\fixtures\v156\CONCEPT\app, repository file built with repo restore).</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_TSN.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1TsnTest = class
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
    procedure M1TsnCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.Math,
  System.DateUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine;

type
  /// <summary>Rows of a JSON array answer, every value read as text (null as empty).</summary>
  TJRows = class
  strict private
    FItems: TObjectList<TDictionary<string, string>>;
  public
    /// <summary>Parses the first JSON array of an engine stdout; no array gives no rows.</summary>
    /// <param name="pText">Engine stdout.</param>
    /// <returns>The rows; the caller frees them.</returns>
    class function Parse(const pText: string): TJRows;
    /// <summary>Whether the stdout holds one parseable JSON document.</summary>
    /// <param name="pText">Engine stdout.</param>
    /// <returns>True when it parses.</returns>
    class function IsJson(const pText: string): Boolean;
    /// <summary>Creates an empty set.</summary>
    constructor Create;
    /// <summary>Frees the rows.</summary>
    destructor Destroy; override;
    /// <summary>Number of rows.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>One value.</summary>
    /// <param name="pRow">0-based row.</param>
    /// <param name="pKey">Field name.</param>
    /// <returns>The text; empty when missing.</returns>
    function Get(pRow: Integer; const pKey: string): string;
    /// <summary>The rows whose field equals a text.</summary>
    /// <param name="pKey">Field name.</param>
    /// <param name="pValue">Wanted text (case-insensitive).</param>
    /// <returns>The 0-based rows.</returns>
    function Idx(const pKey, pValue: string): TArray<Integer>;
  end;

constructor TJRows.Create;
begin
  inherited Create;
  FItems:= TObjectList<TDictionary<string, string>>.Create(True);
end;

destructor TJRows.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

class function TJRows.IsJson(const pText: string): Boolean;
begin
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  Result:= J <> nil;
  J.Free;
end;

class function TJRows.Parse(const pText: string): TJRows;
begin
  Result:= TJRows.Create;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if V is TJSONObject then
        begin
          var D: TDictionary<string, string>:= TDictionary<string, string>.Create;
          for var P: TJSONPair in TJSONObject(V) do
            D.AddOrSetValue(P.JsonString.Value, (if P.JsonValue is TJSONNull then '' else P.JsonValue.Value));
          Result.FItems.Add(D);
        end;
  finally
    J.Free;
  end;
end;

function TJRows.Count: Integer;
begin
  Result:= FItems.Count;
end;

function TJRows.Get(pRow: Integer; const pKey: string): string;
begin
  Result:= '';
  if (pRow >= 0) and (pRow < FItems.Count) then
    FItems[pRow].TryGetValue(pKey, Result);
end;

function TJRows.Idx(const pKey, pValue: string): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to FItems.Count - 1 do
    if SameText(Get(I, pKey), pValue) then
      Result:= Result + [I];
end;

/// <summary>Sort rank of a place: project, repository, library.</summary>
function Rank(const pPlace: string): Integer;
begin
  if pPlace = 'project' then
    Result:= 0
  else if pPlace = 'repository' then
    Result:= 1
  else
    Result:= 2;
end;

/// <summary>The lines of a stdout without the trailing empty ones.</summary>
function TextLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pText.Split([#10]) do
    Result:= Result + [S.TrimRight([#13])];
  while (Length(Result) > 0) and (Result[High(Result)] = '') do
    SetLength(Result, Length(Result) - 1);
end;

/// <summary>One line by index; empty when out of range.</summary>
function IfEmpty(const pLines: TArray<string>; pIdx: Integer): string;
begin
  Result:= (if InRange(pIdx, 0, High(pLines)) then pLines[pIdx] else '');
end;
procedure TDLT2m1TsnTest.SetupFixture;  // dl:ok cyclomatic-complexity@5a26, cognitive-complexity@dcc6 -- REVIEWED 2026-12-04 DTEST2m: one-script twin: straight-line list of the runner checks
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mtsn');
  try
    Fx.CopyFixture('tests\fixtures\v156\CONCEPT\app', 'app');
    Fx.CopyFixture('tests\fixtures\v156\CONCEPT\app', 'norepo');
    Fx.Put('norepo\_D-RAG\drag-lint-project.json', '{ }'#13#10);
    var DlRepo: string:= Fx.P('app\repo\App.dlrepo');
    var A: string:= Fx.P('app.sqlite');
    var N: string:= Fx.P('norepo.sqlite');
    var Rr: TDLRunResult:= TTwinKit.Eng(Fx, ['repo', 'restore', '--in', Fx.P('app\repo\App.txt'), '--repo', DlRepo]);
    FRec.Add('setup repo restore', (Rr.ExitCode = 0) and FileExists(DlRepo), 'rc ' + IntToStr(Rr.ExitCode));
    FRec.Add('setup index --project', TTwinKit.Eng(Fx, ['index', '--project', Fx.P('app\App.dproj'), '--db', A]).ExitCode = 0, 'index failed');
    FRec.Add('setup index with no repository', TTwinKit.Eng(Fx, ['index', '--project', Fx.P('norepo\App.dproj'), '--db', N]).ExitCode = 0, 'index failed');

    // N-A query --name
    var R: TDLRunResult:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json']);
    var Rows: TJRows:= TJRows.Parse(R.StdOut);
    try
      var RepoRows: TArray<Integer>:= Rows.Idx('kind', 'repo-field');
      var Good: Integer:= 0;
      var Q: TArray<string>:= nil;
      for var I: Integer in RepoRows do
      begin
        Q:= Q + [Rows.Get(I, 'qualified_name')];
        if (Rows.Get(I, 'place') = 'repository') and (Rows.Get(I, 'id') = '0') and SameText(Rows.Get(I, 'file'), DlRepo) and (Rows.Get(I, 'start_line') = '0') then
          Inc(Good);
      end;
      FRec.Add('N-A1 two repo-field rows', (R.ExitCode = 0) and (Length(RepoRows) = 2) and TTwinKit.Has(Q, 'CUSTOMERS.NAME') and TTwinKit.Has(Q, 'SUPPLIERS.NAME') and (Good = 2), 'rc ' + IntToStr(R.ExitCode) + ' repo rows ' + IntToStr(Length(RepoRows)) + ' good ' + IntToStr(Good));
      var Sym: Integer:= 0;
      var SymBad: Integer:= 0;
      for var I: Integer:= 0 to Rows.Count - 1 do
        if not (SameText(Rows.Get(I, 'kind'), 'repo-field') or SameText(Rows.Get(I, 'kind'), 'repo-table')) then
        begin
          Inc(Sym);
          if Rows.Get(I, 'place') <> 'project' then
            Inc(SymBad);
        end;
      FRec.Add('N-A2 every symbol row has place project', (Sym >= 1) and (SymBad = 0), 'symbol rows ' + IntToStr(Sym));
      var SortedOk: Boolean:= True;
      for var I: Integer:= 1 to Rows.Count - 1 do
        if Rank(Rows.Get(I, 'place')) < Rank(Rows.Get(I - 1, 'place')) then
          SortedOk:= False;
      FRec.Add('N-A3 project rows before repository rows', SortedOk and (Rows.Count >= 3), 'rows ' + IntToStr(Rows.Count));  // dl:ok magic-literal@6f84 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'CUSTOMERS', '--db', A, '--json']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      var Tab: TArray<Integer>:= Rows.Idx('kind', 'repo-table');
      FRec.Add('N-A4 CUSTOMERS is one repo-table row', (Length(Tab) = 1) and (Rows.Get(Tab[0], 'qualified_name') = 'CUSTOMERS') and (Rows.Get(Tab[0], 'place') = 'repository'), 'rows ' + IntToStr(Rows.Count));
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'customers.name', '--db', A, '--json']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('N-A5 a dotted --name is TABLE.FIELD, case-insensitive', (Length(Rows.Idx('kind', 'repo-field')) = 1) and (R.ExitCode = 0), 'rc ' + IntToStr(R.ExitCode));
    finally
      Rows.Free;
    end;

    // N-B text
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A]);
    var Lines: TArray<string>:= TextLines(R.StdOut);
    var OldHead: Boolean:= (Length(Lines) >= 2) and TRegEx.IsMatch(Lines[0], '^kind\s+name\s+qualified_name$') and TRegEx.IsMatch(Lines[1], '^-{75}$');
    var Body: TArray<string>:= nil;
    for var I: Integer:= 2 to Length(Lines) - 2 do
      Body:= Body + [Lines[I]];
    var ProjLines: TArray<string>:= nil;
    var RepoLines: Integer:= 0;
    for var S: string in Body do
    begin
      if S.EndsWith(' place=project') then
        ProjLines:= ProjLines + [S];
      if TRegEx.IsMatch(S, '^repo-field\s+NAME\s+\w+\.NAME\b.* place=repository$') then
        Inc(RepoLines);
    end;
    FRec.Add('N-B1 header and rule line as before', OldHead, IfEmpty(Lines, 0));
    FRec.Add('N-B2 symbol lines end in place=project, repository lines start with repo-field', (Length(ProjLines) >= 1) and (RepoLines = 2) and (Length(ProjLines) + RepoLines = Length(Body)), IntToStr(Length(ProjLines)) + ' project, ' + IntToStr(RepoLines) + ' repo, ' + IntToStr(Length(Body)) + ' body');
    FRec.Add('N-B3 count line as before and counts repository rows', (Length(Lines) > 0) and TRegEx.IsMatch(Lines[High(Lines)], '^' + IntToStr(Length(Body)) + ' match\(es\)$'), IfEmpty(Lines, High(Lines)));
    var OldOk: Integer:= 0;
    for var S: string in ProjLines do
      if TRegEx.IsMatch(S.Replace(' place=project', ''), '^\w+\s+\S+\s+\S+') then
        Inc(OldOk);
    FRec.Add('N-B4 project lines are pre-1.56 lines plus the token', OldOk = Length(ProjLines), 'old ' + IntToStr(OldOk));

    // N-C --place
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json', '--place', 'project']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('N-C1 --place project drops repository rows', (Length(Rows.Idx('place', 'project')) = Rows.Count) and (Rows.Count >= 1) and (R.ExitCode = 0), 'rows ' + IntToStr(Rows.Count));
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json', '--place', 'repository']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('N-C2 --place repository keeps only repository rows', (Rows.Count = 2) and (Length(Rows.Idx('place', 'repository')) = 2) and (R.ExitCode = 0), 'rows ' + IntToStr(Rows.Count));
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--place', 'bogus']);
    FRec.Add('N-C3 --place bogus is exit 2 with the usage line', (R.ExitCode = 2) and R.StdErr.Contains('ERROR: --place accepts library, project, repository'), 'rc ' + IntToStr(R.ExitCode) + ' err ' + R.StdErr);
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json', '--place', 'library']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('N-C4 --place library with no library index is exit 1, no row', (R.ExitCode = 1) and (Rows.Count = 0), 'rc ' + IntToStr(R.ExitCode));
    finally
      Rows.Free;
    end;

    // N-D notes on stderr
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json']);
    FRec.Add('N-D1 repository copy note', TRegEx.IsMatch(R.StdErr, '^repository: copy from \d{4}-\d\d-\d\d \d\d:\d\d of ', [roMultiLine]), R.StdErr);
    FRec.Add('N-D2 library: not configured, stdout stays one JSON document', TRegEx.IsMatch(R.StdErr, '^library: not configured', [roMultiLine]) and TJRows.IsJson(R.StdOut), R.StdErr);
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json', '--place', 'project']);
    FRec.Add('N-D3 --place project prints no repository or library note', not R.StdErr.Contains('repository:') and not R.StdErr.Contains('library:'), R.StdErr);
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', N, '--json']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('N-D4 repository: not configured, no repository row', TRegEx.IsMatch(R.StdErr, '^repository: not configured', [roMultiLine]) and (Length(Rows.Idx('place', 'repository')) = 0), R.StdErr);
    finally
      Rows.Free;
    end;
    var LibDb: string:= Fx.P('lib\library-Win64.sqlite');
    TDirectory.CreateDirectory(Fx.P('lib'));
    TFile.Copy(N, LibDb, True);
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'TfrmMain', '--db', A, '--db', LibDb, '--json']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('N-D5 library rows carry place library, after the project rows', (Length(Rows.Idx('place', 'library')) >= 1) and not R.StdErr.Contains('library: not configured') and (Rows.Count > 0) and (Rows.Get(Rows.Count - 1, 'place') = 'library'), 'rows ' + IntToStr(Rows.Count));
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'TfrmMain', '--db', A, '--db', LibDb, '--json', '--place', 'project']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('N-D6 --place project with a library index has no library row', (Length(Rows.Idx('place', 'project')) = Rows.Count) and (Rows.Count >= 1), 'rows ' + IntToStr(Rows.Count));
    finally
      Rows.Free;
    end;
    var Old: TDateTime:= TFile.GetLastWriteTimeUtc(DlRepo);
    TFile.SetLastWriteTimeUtc(DlRepo, IncMinute(Old, 5));  // dl:ok magic-literal@ef7a -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    try
      R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json']);
      FRec.Add('N-D7 a touched repository file gives the stale note with the refresh command', TRegEx.IsMatch(R.StdErr, '^repository: copy from .* is stale \(.* changed since\); refresh: drag-lint index --project ', [roMultiLine]), R.StdErr);
    finally
      TFile.SetLastWriteTimeUtc(DlRepo, Old);
    end;

    // T-A query --text
    R:= TTwinKit.Eng(Fx, ['query', '--text', 'Customer name', '--db', A, '--json']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      var Good: Integer:= 0;
      var Repo: TArray<Integer>:= Rows.Idx('source', 'repo');
      for var I: Integer in Repo do
        if (Rows.Get(I, 'place') = 'repository') and SameText(Rows.Get(I, 'file_path'), DlRepo) and (Rows.Get(I, 'start_line') = '0') and (Rows.Get(I, 'enclosing') = 'CUSTOMERS.NAME') and (Rows.Get(I, 'kind') = 'caption') then
          Inc(Good);
      FRec.Add('T-A1 a repository text row', (R.ExitCode = 0) and (Length(Repo) >= 1) and (Good >= 1), 'rc ' + IntToStr(R.ExitCode) + ' repo rows ' + IntToStr(Length(Repo)));
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--text', 'NAME', '--db', A, '--json', '--source', 'pas']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('T-A2 a .pas literal row has place project', (Rows.Count >= 1) and (Length(Rows.Idx('place', 'project')) = Rows.Count) and (R.ExitCode = 0), 'rows ' + IntToStr(Rows.Count));
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--text', 'Customer name', '--db', A, '--json', '--place', 'project']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('T-A3 --place project drops the repository text rows', Length(Rows.Idx('source', 'repo')) = 0, 'repo rows');
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--text', 'Customer name', '--db', A, '--place', 'bogus']);
    FRec.Add('T-A4 --place bogus is exit 2', R.ExitCode = 2, 'rc ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['query', '--text', 'Customer name', '--db', A]);
    Lines:= TextLines(R.StdOut);
    var TextHit: string:= '';
    for var S: string in Lines do
      if S.Contains('[repo/caption]') then
      begin
        TextHit:= S;
        Break;
      end;
    FRec.Add('T-A5 text line has [repo/caption] and place=repository', (TextHit <> '') and TRegEx.IsMatch(TextHit, '^.+:0:0  \[repo/caption\]  .* -> CUSTOMERS\.NAME place=repository$'), TextHit);
    FRec.Add('T-A6 the count line is as before', (Length(Lines) > 0) and TRegEx.IsMatch(Lines[High(Lines)], '^\d+ match\(es\)$'), IfEmpty(Lines, High(Lines)));

    // F-A find-unit
    var Join: string:= Fx.P('app\uJoin.pas');
    R:= TTwinKit.Eng(Fx, ['find-unit', '--name', 'CopyName', '--in', Join, '--db', A, '--json']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('F-A1 find-unit --json edit carries place project', (R.ExitCode = 0) and (Rows.Count >= 1) and (Rows.Get(0, 'place') = 'project') and (Rows.Get(0, 'unit') = 'uTools'), 'rc ' + IntToStr(R.ExitCode));
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['find-unit', '--name', 'CopyName', '--in', Join, '--db', A]);
    Lines:= TextLines(R.StdOut);
    var Dry: Integer:= 0;
    for var S: string in Lines do
      if TRegEx.IsMatch(S, '^Dry run: add unit "uTools"\. Pass --apply to write\. place=project$') then
        Inc(Dry);
    FRec.Add('F-A2 Dry run line plus place=project', Dry = 1, R.StdOut);
    FRec.Add('F-A3 no repository note', not R.StdErr.Contains('repository:'), R.StdErr);
    R:= TTwinKit.Eng(Fx, ['find-unit', '--name', 'CopyName', '--in', Join, '--db', A, '--place', 'repository']);
    FRec.Add('F-A4 --place repository resolves nothing, exit 1', R.ExitCode = 1, 'rc ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['find-unit', '--name', 'CopyName', '--in', Join, '--db', A, '--place', 'bogus']);
    FRec.Add('F-A5 --place bogus is exit 2', R.ExitCode = 2, 'rc ' + IntToStr(R.ExitCode));

    // W1-4 --quiet
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json', '--quiet']);
    Rows:= TJRows.Parse(R.StdOut);
    try
      FRec.Add('W1-4a query --name --quiet has no notes', not R.StdErr.Contains('repository:') and not R.StdErr.Contains('library:') and TJRows.IsJson(R.StdOut) and (Rows.Count >= 1), R.StdErr);
    finally
      Rows.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['query', '--text', 'Customer name', '--db', A, '--json', '--quiet']);
    FRec.Add('W1-4b query --text --quiet has no notes', not R.StdErr.Contains('repository:') and not R.StdErr.Contains('library:'), R.StdErr);
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', N, '--json', '--quiet']);
    FRec.Add('W1-4c no repository: no not-configured note under --quiet', not R.StdErr.Contains('repository:'), R.StdErr);
    R:= TTwinKit.Eng(Fx, ['find-unit', '--name', 'CopyName', '--in', Join, '--db', A, '--quiet']);
    Lines:= TextLines(R.StdOut);
    Dry:= 0;
    for var S: string in Lines do
      if S.StartsWith('Dry run: add unit "uTools"') then
        Inc(Dry);
    FRec.Add('W1-4d find-unit --quiet has no library note', not R.StdErr.Contains('library:') and (Dry = 1), R.StdErr);
    R:= TTwinKit.Eng(Fx, ['query', '--name', 'NAME', '--db', A, '--json']);
    FRec.Add('W1-4e control: without --quiet the notes are printed', TRegEx.IsMatch(R.StdErr, '^library: not configured', [roMultiLine]), R.StdErr);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1TsnTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1TsnTest.M1TsnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1TsnCheck', ['setup repo restore',
    'setup index --project',
    'setup index with no repository',
    'N-A1 two repo-field rows',
    'N-A2 every symbol row has place project',
    'N-A3 project rows before repository rows',
    'N-A4 CUSTOMERS is one repo-table row',
    'N-A5 a dotted --name is TABLE.FIELD, case-insensitive',
    'N-B1 header and rule line as before',
    'N-B2 symbol lines end in place=project, repository lines start with repo-field',
    'N-B3 count line as before and counts repository rows',
    'N-B4 project lines are pre-1.56 lines plus the token',
    'N-C1 --place project drops repository rows',
    'N-C2 --place repository keeps only repository rows',
    'N-C3 --place bogus is exit 2 with the usage line',
    'N-C4 --place library with no library index is exit 1, no row',
    'N-D1 repository copy note',
    'N-D2 library: not configured, stdout stays one JSON document',
    'N-D3 --place project prints no repository or library note',
    'N-D4 repository: not configured, no repository row',
    'N-D5 library rows carry place library, after the project rows',
    'N-D6 --place project with a library index has no library row',
    'N-D7 a touched repository file gives the stale note with the refresh command',
    'T-A1 a repository text row',
    'T-A2 a .pas literal row has place project',
    'T-A3 --place project drops the repository text rows',
    'T-A4 --place bogus is exit 2',
    'T-A5 text line has [repo/caption] and place=repository',
    'T-A6 the count line is as before',
    'F-A1 find-unit --json edit carries place project',
    'F-A2 Dry run line plus place=project',
    'F-A3 no repository note',
    'F-A4 --place repository resolves nothing, exit 1',
    'F-A5 --place bogus is exit 2',
    'W1-4a query --name --quiet has no notes',
    'W1-4b query --text --quiet has no notes',
    'W1-4c no repository: no not-configured note under --quiet',
    'W1-4d find-unit --quiet has no library note',
    'W1-4e control: without --quiet the notes are printed']);
  TDUnitX.RegisterTestFixture(TDLT2m1TsnTest);

end.