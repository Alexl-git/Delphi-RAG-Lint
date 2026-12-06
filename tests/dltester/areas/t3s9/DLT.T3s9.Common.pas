unit DLT.T3s9.Common;

/// <summary>Shared helpers of the t3s9 twins (DTEST3 slice 9, 1.67): the "// FIRE rule" fixture scan, the finding keys the FIRE runners compare ('file.pas:12 rule'), the rule catalogue row of `rules --json` and an all-rows `sql` read.</summary>
/// <remarks>Every engine call is a spawned engine (DLT.T3s1.Common TT3.Go). A fixture line that must report carries "// FIRE &lt;rule&gt;"; the scan reads it from the fixture folder, so a new FIRE line is a new test id the day the fixture grows (the runners count their Check lines the same way).</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>The id texts and options of one "// FIRE" fixture block (the runners differ only in these wordings).</summary>
  TFireCfg = record
    /// <summary>Format of the "silent elsewhere" id: %0:s case, %1:s rule, %2:d FIRE-line count.</summary>
    FmtSilent: string;
    /// <summary>Format of the "plain lint-all reports exactly the FIRE lines" id: %0:s case, %1:s rule.</summary>
    FmtPlain: string;
    /// <summary>Format of the overlap id: %0:s case.</summary>
    FmtOverlap: string;
    /// <summary>True when the block has the "no file FAILED to index" check (EXTFIX-165).</summary>
    FailedIndexCheck: Boolean;
    /// <summary>The earlier rules that must not report on a FIRE line.</summary>
    Older: TArray<string>;
  end;

  /// <summary>Static helpers shared by the t3s9 twins.</summary>
  TT9 = class  // dl:ok high-response@4330 -- REVIEWED 2026-12-06 DTEST3: static helper class shared by the t3s9 twins (same as TT3 in t3s1)
  public
    /// <summary>The runners' Get-Wanted: every line of the fixture sources that carries "// FIRE pRule".</summary>
    /// <param name="pDir">Folder of the fixture sources.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pRecurse">True to scan sub folders too (Get-ChildItem -Recurse).</param>
    /// <param name="pWithDpr">True to scan *.dpr as well as *.pas.</param>
    /// <returns>'File.pas:12 rule' per FIRE line, files in name order.</returns>
    class function Fire(const pDir, pRule: string; pRecurse, pWithDpr: Boolean): TArray<string>;
    /// <summary>The ids of one fixture block in the runner's order: indexed, [no FAILED], per rule fires / silent / plain, overlap.</summary>
    /// <param name="pCase">Case name (folder name).</param>
    /// <param name="pSrc">Folder of the case's fixture sources.</param>
    /// <param name="pRules">The rule ids.</param>
    /// <param name="pCfg">The id wordings.</param>
    /// <returns>The ids.</returns>
    class function FireIds(const pCase, pSrc: string; const pRules: TArray<string>; const pCfg: TFireCfg): TArray<string>;
    /// <summary>The runners' per-fixture block: every rule must fire on its FIRE lines, stay silent elsewhere, report exactly those lines in a plain lint-all, and no earlier rule may report on a FIRE line.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pCase">Case name.</param>
    /// <param name="pSrc">Folder of the case's sources (already copied into the scratch folder).</param>
    /// <param name="pDb">The index DB to create.</param>
    /// <param name="pCfgFile">The `--config` file.</param>
    /// <param name="pRules">The rule ids.</param>
    /// <param name="pCfg">The id wordings.</param>
    class procedure FireCase(pFx: TC4Fx; pRec: TC4Rec; const pCase, pSrc, pDb, pCfgFile: string; const pRules: TArray<string>; const pCfg: TFireCfg);
    /// <summary>The FP165 runners' check: a one-file fixture is linted with one rule and the rule must fire exactly on the lines ending in `// TP`.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pFileName">Fixture file name.</param>
    /// <param name="pSource">Fixture text (LF is fine; it is written as CRLF ASCII).</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pGot">Distinct sorted lines of the findings of the rule, comma separated.</param>
    /// <param name="pWant">The TP lines, comma separated.</param>
    class procedure TpLines(pFx: TC4Fx; const pFileName, pSource, pRule: string; out pGot, pWant: string);
    /// <summary>Reads a fixture text of this area (tests\dltester\areas\t3s9\fixtures, kept as .txt so the index never sees them as sources).</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    class function Fix(const pName: string): string;
    /// <summary>The runners' Index-Fixture: `index DIR --db DB`; a failing index stops the whole script (the runner throws).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDir">Folder to index.</param>
    /// <param name="pDb">The index DB to create.</param>
    /// <exception cref="EInOutError">The index exit code is not 0.</exception>
    class procedure IndexOrRaise(pFx: TC4Fx; const pDir, pDb: string);
    /// <summary>The text of the newest .dot file under an `ask --out-root` folder.</summary>
    /// <param name="pOut">The --out-root folder.</param>
    /// <returns>The text; empty when there is none.</returns>
    class function DotText(const pOut: string): string;
    /// <summary>The runners' Read-States / Read-Stages: 'a=b' per data row of the newest CSV, sorted.</summary>
    /// <param name="pOut">The --out-root folder.</param>
    /// <param name="pMask">CSV file mask.</param>
    /// <param name="pColA">First column.</param>
    /// <param name="pSep">Separator between the two cells.</param>
    /// <param name="pColB">Second column.</param>
    /// <returns>The pairs, sorted.</returns>
    class function CsvPairs(const pOut, pMask, pColA, pSep, pColB: string): TArray<string>;
    /// <summary>The prologue of the FIRE-line runners: the fixture is copied to src, an empty config is written and src is indexed into p.sqlite.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pFixtureRel">Repo-relative fixture folder.</param>
    /// <param name="pSrc">The scratch source folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pCfg">The `--config` file.</param>
    class procedure PrepareSrc(pFx: TC4Fx; const pFixtureRel: string; out pSrc, pDb, pCfg: string);
    /// <summary>The runners' Short / Get-Found key of every finding: 'file.pas:12 rule'.</summary>
    /// <param name="pAll">The findings.</param>
    /// <returns>One key per finding, in finding order.</returns>
    class function Keys(const pAll: TArray<TTwinFind>): TArray<string>;
    /// <summary>PowerShell -contains on a string list (ordinal, case-insensitive like -contains).</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pItem">The item.</param>
    /// <returns>True when present.</returns>
    class function Has(const pList: TArray<string>; const pItem: string): Boolean;
    /// <summary>The finding keys of pGot that are not in pWant (the runners' "silent elsewhere" extras).</summary>
    /// <param name="pGot">Found keys.</param>
    /// <param name="pWant">Wanted keys.</param>
    /// <returns>The extras, in order.</returns>
    class function Extra(const pGot, pWant: TArray<string>): TArray<string>;
    /// <summary>The `rules --json` catalogue row of one rule (the runners' `$cat.rules | Where id -eq`).</summary>
    /// <param name="pFx">The scratch fixture (the cwd of the spawned engine).</param>
    /// <param name="pId">Rule id.</param>
    /// <param name="pCount">Number of rows with that id.</param>
    /// <param name="pCategory">Category of the first row.</param>
    /// <param name="pSeverity">default_severity of the first row.</param>
    /// <param name="pEnabled">default_enabled of the first row.</param>
    /// <param name="pRaw">The row text for the failure detail.</param>
    class procedure RuleRow(pFx: TC4Fx; const pId: string; out pCount: Integer; out pCategory, pSeverity: string; out pEnabled: Boolean; out pRaw: string);
    /// <summary>`sql --db --query --json --limit 0` (every row) mapped onto the column names; JSON null becomes an empty cell.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The rows; empty when the output is not JSON.</returns>
    class function SqlAll(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
    /// <summary>The newest file (by write time) of a folder tree matching a mask (the runners' Newest).</summary>
    /// <param name="pDir">The root folder.</param>
    /// <param name="pMask">File mask.</param>
    /// <returns>The full path; empty when none.</returns>
    class function Newest(const pDir, pMask: string): string;
    /// <summary>The records of a CSV file (Import-Csv): quoted cells, doubled quotes, header row first.</summary>
    /// <param name="pFile">Absolute path of the UTF-8 CSV.</param>
    /// <returns>The rows including the header; empty when the file is absent.</returns>
    class function Csv(const pFile: string): TArray<TArray<string>>;
    /// <summary>Value of one column of one CSV row by the header name.</summary>
    /// <param name="pRows">The rows from Csv (row 0 = header).</param>
    /// <param name="pRow">Row index, 1-based over the data rows.</param>
    /// <param name="pCol">Header name.</param>
    /// <returns>The cell; empty when the column or row is absent.</returns>
    class function Cell(const pRows: TArray<TArray<string>>; pRow: Integer; const pCol: string): string;
    /// <summary>One member of the "emitter" object of the newest meta.json under an `ask --out-root` folder, as an integer.</summary>
    /// <param name="pOutRoot">The --out-root folder.</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The value; -1 when the file or the member is absent.</returns>
    class function MetaInt(const pOutRoot, pKey: string): Integer;
    /// <summary>Whether a Boolean member of the "emitter" object of the newest meta.json has the wanted value.</summary>
    /// <param name="pOutRoot">The --out-root folder.</param>
    /// <param name="pKey">Member name.</param>
    /// <param name="pWant">The wanted value.</param>
    /// <returns>True when present and equal.</returns>
    class function MetaFlag(const pOutRoot, pKey: string; pWant: Boolean): Boolean;
    /// <summary>The emitter object of the newest meta.json as compact JSON text (the runners' "$e | ConvertTo-Json" failure detail).</summary>
    /// <param name="pOutRoot">The --out-root folder.</param>
    /// <returns>The text; empty when absent.</returns>
    class function MetaText(const pOutRoot: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

class function TT9.Fire(const pDir, pRule: string; pRecurse, pWithDpr: Boolean): TArray<string>;
begin
  Result:= nil;
  var Opt: TSearchOption:= (if pRecurse then TSearchOption.soAllDirectories else TSearchOption.soTopDirectoryOnly);
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*.pas', Opt);
  if pWithDpr then
    Files:= Files + TDirectory.GetFiles(pDir, '*.dpr', Opt);
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(ExtractFileName(pA), ExtractFileName(pB));
      if Result = 0 then
        Result:= CompareText(pA, pB);
    end));
  for var F: string in Files do
  begin
    var N: Integer:= 0;
    for var L: string in TFile.ReadAllLines(F) do
    begin
      Inc(N);
      if C4Rx(L, '// FIRE ' + pRule + '\b') then
        Result:= Result + [Format('%s:%d %s', [ExtractFileName(F), N, pRule])];
    end;
  end;
end;

class function TT9.FireIds(const pCase, pSrc: string; const pRules: TArray<string>; const pCfg: TFireCfg): TArray<string>;
begin
  Result:= [pCase + ' indexed'];
  if pCfg.FailedIndexCheck then
    Result:= Result + [pCase + ' no file FAILED to index'];
  for var R: string in pRules do
  begin
    var Want: TArray<string>:= Fire(pSrc, R, True, True);
    for var W: string in Want do
      Result:= Result + [pCase + ' fires ' + W];
    Result:= Result + [Format(pCfg.FmtSilent, [pCase, R, Length(Want)]), Format(pCfg.FmtPlain, [pCase, R])];
  end;
  Result:= Result + [Format(pCfg.FmtOverlap, [pCase])];
end;

class procedure TT9.FireCase(pFx: TC4Fx; pRec: TC4Rec; const pCase, pSrc, pDb, pCfgFile: string; const pRules: TArray<string>; const pCfg: TFireCfg);  // dl:ok too-many-parameters@310b -- REVIEWED 2026-12-06 DTEST3: the parameters of the runner per-fixture block, one shared routine for two twins
begin
  var Ix: string:= TT3.Go(pFx, ['index', pSrc, '--db', pDb]).Both;
  pRec.Add(pCase + ' indexed', TFile.Exists(pDb));
  if pCfg.FailedIndexCheck then
    pRec.Add(pCase + ' no file FAILED to index', not C4Rx(Ix, 'FAILED to index|ERROR indexing'), Ix);
  var Plain: TArray<string>:= Keys(TT3.Finds(pFx, ['lint-all', '--db', pDb, '--config', pCfgFile]));
  var Lines: TArray<string>:= nil;
  for var R: string in pRules do
  begin
    var Want: TArray<string>:= Fire(pSrc, R, True, True);
    var Got: TArray<string>:= Keys(TT3.Finds(pFx, ['lint-all', '--db', pDb, '--config', pCfgFile, '--rule', R]));
    for var W: string in Want do
      pRec.Add(pCase + ' fires ' + W, Has(Got, W));
    var Extras: TArray<string>:= Extra(Got, Want);
    pRec.Add(Format(pCfg.FmtSilent, [pCase, R, Length(Want)]), Length(Extras) = 0, string.Join(', ', Extras));
    var Mine: TArray<string>:= nil;
    for var K: string in Plain do
      if K.EndsWith(' ' + R, True) then
        Mine:= Mine + [K];
    var Miss: TArray<string>:= Extra(Want, Mine);
    var More: TArray<string>:= Extra(Mine, Want);
    pRec.Add(Format(pCfg.FmtPlain, [pCase, R]), (Length(Miss) = 0) and (Length(More) = 0),
      '(missing: ' + string.Join(', ', Miss) + '; extra: ' + string.Join(', ', More) + ')');
    for var W: string in Want do
      Lines:= Lines + [W.Substring(0, W.IndexOf(' '))];
  end;
  var Overlap: TArray<string>:= nil;
  for var K: string in Plain do
  begin
    var Sp: Integer:= K.IndexOf(' ');
    if Has(pCfg.Older, K.Substring(Sp + 1)) and Has(Lines, K.Substring(0, Sp)) then
      Overlap:= Overlap + [K];
  end;
  pRec.Add(Format(pCfg.FmtOverlap, [pCase]), Length(Overlap) = 0, string.Join(', ', Overlap));
end;
class procedure TT9.TpLines(pFx: TC4Fx; const pFileName, pSource, pRule: string; out pGot, pWant: string);
begin
  pFx.Put(pFileName, pSource);
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TTwinFind in TT3.Finds(pFx, ['lint', pFx.P(pFileName), '--quiet', '--rules-dir', TDLPaths.Repo('rules'), '--rule', pRule]) do
      if (F.Rule = pRule) and (Lines.IndexOf(F.Line) < 0) then
        Lines.Add(F.Line);
    Lines.Sort;
    pGot:= '';
    for var L: Integer in Lines do
      pGot:= pGot + (if pGot = '' then '' else ',') + IntToStr(L);
  finally
    Lines.Free;
  end;
  pWant:= '';
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pFx.P(pFileName)) do
  begin
    Inc(N);
    if C4Rx(L, '//\s*TP\b') then
      pWant:= pWant + (if pWant = '' then '' else ',') + IntToStr(N);
  end;
end;
class function TT9.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t3s9\fixtures\' + pName), TEncoding.ASCII);
end;
class procedure TT9.IndexOrRaise(pFx: TC4Fx; const pDir, pDb: string);
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pDir, '--db', pDb]);
  if R.ExitCode <> 0 then
    raise EInOutError.Create('index failed: ' + R.Both);
end;

class function TT9.DotText(const pOut: string): string;
begin
  var F: string:= Newest(pOut, '*.dot');
  Result:= (if F = '' then '' else TFile.ReadAllText(F, TEncoding.UTF8));
end;

class function TT9.CsvPairs(const pOut, pMask, pColA, pSep, pColB: string): TArray<string>;
begin
  Result:= nil;
  var Rows: TArray<TArray<string>>:= Csv(Newest(pOut, pMask));
  for var I: Integer:= 1 to High(Rows) do
    Result:= Result + [Cell(Rows, I, pColA) + pSep + Cell(Rows, I, pColB)];
  TArray.Sort<string>(Result);
end;

class procedure TT9.PrepareSrc(pFx: TC4Fx; const pFixtureRel: string; out pSrc, pDb, pCfg: string);
begin
  pFx.CopyFixture(pFixtureRel, 'src');
  pFx.Put('cfg.json', '{}');
  pSrc:= pFx.P('src');
  pDb:= pFx.P('p.sqlite');
  pCfg:= pFx.P('cfg.json');
  TT3.Go(pFx, ['index', pSrc, '--db', pDb]);
end;
class function TT9.Keys(const pAll: TArray<TTwinFind>): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    Result:= Result + [Format('%s:%d %s', [F.FileName, F.Line, F.Rule])];
end;

class function TT9.Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

class function TT9.Extra(const pGot, pWant: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pGot do
    if not Has(pWant, S) then
      Result:= Result + [S];
end;

class procedure TT9.RuleRow(pFx: TC4Fx; const pId: string; out pCount: Integer; out pCategory, pSeverity: string; out pEnabled: Boolean; out pRaw: string);
begin
  pCount:= 0;
  pCategory:= '';
  pSeverity:= '';
  pEnabled:= False;
  pRaw:= '';
  var Txt: string:= TT3.Go(pFx, ['rules', '--json']).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  var J: TJSONValue:= (if B < 0 then nil else TJSONObject.ParseJSONValue(Txt.Substring(B)));
  try
    var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
        if C4Str(R, 'id') = pId then
        begin
          Inc(pCount);
          if pCount = 1 then
          begin
            pCategory:= C4Str(R, 'category');
            pSeverity:= C4Str(R, 'default_severity');
            pEnabled:= C4IsTrue(R, 'default_enabled');
            pRaw:= R.ToJSON;
          end;
        end;
  finally
    J.Free;
  end;
end;

class function TT9.SqlAll(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--query', pQuery, '--json', '--limit', '0']).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J = nil then
      Exit;
    var Cs: TJSONValue:= J.FindValue('columns');  // dl:ok duplicate-code@7598 -- REVIEWED 2026-12-06 DTEST3: the helper mirrors a sibling helper of ANOTHER area (t3s3; a lane edits only its own area folder, tests\dltester\README.md, Slicing) and adds --limit 0 (every row); sharing it would mean editing that area
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [(if C is TJSONString then C.Value else C4Str(C, 'name'))];
    var Rs: TJSONValue:= J.FindValue('rows');
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if R is TJSONArray then
          for var V: TJSONValue in TJSONArray(R) do
            Row:= Row + [(if V is TJSONNull then '' else V.Value)];
        Result.Rows:= Result.Rows + [Row];
      end;
  finally
    J.Free;
  end;
end;

class function TT9.Newest(const pDir, pMask: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pDir) then
    Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pDir, pMask, TSearchOption.soAllDirectories) do
  begin
    var T: TDateTime:= TFile.GetLastWriteTime(F);
    if (Result = '') or (T >= Best) then
    begin
      Result:= F;
      Best:= T;
    end;
  end;
end;

class function TT9.Csv(const pFile: string): TArray<TArray<string>>;
begin
  Result:= nil;
  if not TFile.Exists(pFile) then
    Exit;
  var T: string:= TFile.ReadAllText(pFile, TEncoding.UTF8);
  var Row: TArray<string>:= nil;
  var Cell: string:= '';
  var Quoted: Boolean:= False;
  var I: Integer:= 1;
  while I <= Length(T) do
  begin
    var C: Char:= T[I];
    if Quoted then
    begin
      if C <> '"' then
        Cell:= Cell + C  // dl:ok concat-in-loop@b9f7 -- REVIEWED 2026-12-06 DTEST3: a few characters per cell / line of a small fixture file
      else if (I < Length(T)) and (T[I + 1] = '"') then
      begin
        Cell:= Cell + '"';  // dl:ok concat-in-loop@0dec -- REVIEWED 2026-12-06 DTEST3: a few characters per cell / line of a small fixture file
        Inc(I);
      end
      else
        Quoted:= False;
    end
    else if C = '"' then
      Quoted:= True
    else if C = ',' then
    begin
      Row:= Row + [Cell];
      Cell:= '';
    end
    else if (C = #13) or (C = #10) then
    begin
      if (C = #13) and (I < Length(T)) and (T[I + 1] = #10) then
        Inc(I);
      Row:= Row + [Cell];
      Cell:= '';
      Result:= Result + [Row];
      Row:= nil;
    end
    else
      Cell:= Cell + C;  // dl:ok concat-in-loop@3964 -- REVIEWED 2026-12-06 DTEST3: a few characters per cell / line of a small fixture file
    Inc(I);
  end;
  if (Cell <> '') or (Row <> nil) then
    Result:= Result + [Row + [Cell]];
end;

class function TT9.Cell(const pRows: TArray<TArray<string>>; pRow: Integer; const pCol: string): string;
begin
  Result:= '';
  if (Length(pRows) = 0) or (pRow < 1) or (pRow >= Length(pRows)) then
    Exit;
  for var I: Integer:= 0 to High(pRows[0]) do
    if SameText(pRows[0][I], pCol) and (I <= High(pRows[pRow])) then
      Exit(pRows[pRow][I]);
end;

/// <summary>The "emitter" object of the newest meta.json under pOutRoot; the caller frees the parsed document.</summary>
function ParseEmitter(const pOutRoot: string; out pDoc: TJSONValue): TJSONValue;
begin
  Result:= nil;
  pDoc:= nil;
  var F: string:= TT9.Newest(pOutRoot, 'meta.json');
  if F = '' then
    Exit;
  pDoc:= TJSONObject.ParseJSONValue(TFile.ReadAllText(F, TEncoding.UTF8));
  if pDoc <> nil then
    Result:= pDoc.FindValue('emitter');
end;

class function TT9.MetaInt(const pOutRoot, pKey: string): Integer;
begin
  Result:= -1;
  var Doc: TJSONValue;
  var E: TJSONValue:= ParseEmitter(pOutRoot, Doc);
  try
    var V: TJSONValue:= (if E = nil then nil else E.FindValue(pKey));
    if V is TJSONNumber then
      Result:= TJSONNumber(V).AsInt;
  finally
    Doc.Free;
  end;
end;

class function TT9.MetaFlag(const pOutRoot, pKey: string; pWant: Boolean): Boolean;
begin
  Result:= False;
  var Doc: TJSONValue;
  var E: TJSONValue:= ParseEmitter(pOutRoot, Doc);
  try
    var V: TJSONValue:= (if E = nil then nil else E.FindValue(pKey));
    if V is TJSONBool then
      Result:= TJSONBool(V).AsBoolean = pWant;
  finally
    Doc.Free;
  end;
end;

class function TT9.MetaText(const pOutRoot: string): string;
begin
  Result:= '';
  var Doc: TJSONValue;
  var E: TJSONValue:= ParseEmitter(pOutRoot, Doc);
  try
    if E <> nil then
      Result:= E.ToJSON;
  finally
    Doc.Free;
  end;
end;

end.