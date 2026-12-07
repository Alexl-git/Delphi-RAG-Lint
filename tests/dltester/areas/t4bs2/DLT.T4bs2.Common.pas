unit DLT.T4bs2.Common;

/// <summary>Shared helpers of the t4bs2 twins (DTEST4B slice 2, 1.68): fixtures of this area, plain-lint line matching, purity facts by routine name, the check-id provider of the other twins (DLT.T2c4.Common) is reused as is.</summary>
/// <remarks>Every engine call goes through TT3.Go (DLT.T3s1.Common): a SPAWNED engine in the scratch folder of a TC4Fx. Scratch folders come from TC4Fx (DLT.Temp), never from a literal temp path.</remarks>

interface

uses
  DLT.TwinKit,
  DLT.T2c4.Common;

type
  /// <summary>One row of the purity verdict query: effect_free, effect_summary and effect_witness of a routine.</summary>
  TT4Fact = record
    /// <summary>True when the routine was found in the answer.</summary>
    Found: Boolean;
    /// <summary>The effect_free cell ('1' or '0'; empty when null).</summary>
    Free: string;
    /// <summary>The effect_summary cell.</summary>
    Sum: string;
    /// <summary>The effect_witness cell.</summary>
    Why: string;
  end;

  /// <summary>Static helpers of the t4bs2 twins.</summary>
  TT4 = class
  public
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t4bs2\fixtures\<name>.txt, so the lint never indexes it as Delphi source) as ASCII text.</summary>
    /// <param name="pName">Fixture name; the file is <name>.txt.</param>
    /// <returns>The text.</returns>
    class function Fix(const pName: string): string;
    /// <summary>Writes a fixture of this area into a scratch folder under a name, replacing a UNITNAME token by pUnit when given.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixName">Fixture file name.</param>
    /// <param name="pTarget">Relative target name in the scratch folder.</param>
    /// <param name="pUnit">Text for the token UNITNAME; empty leaves the text unchanged.</param>
    class procedure PutFix(pFx: TC4Fx; const pFixName, pTarget, pUnit: string); overload;
    /// <summary>Writes a fixture of this area into a scratch folder under a name, text unchanged.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixName">Fixture file name.</param>
    /// <param name="pTarget">Relative target name in the scratch folder.</param>
    class procedure PutFix(pFx: TC4Fx; const pFixName, pTarget: string); overload;
    /// <summary>Lines of a text that contain a rule id (the runners' Where-Object -match 'object-leak').</summary>
    /// <param name="pOut">Engine output.</param>
    /// <param name="pRx">Regular expression (case-insensitive).</param>
    /// <returns>The matching lines.</returns>
    class function LinesMatching(const pOut, pRx: string): TArray<string>;
    /// <summary>Whether one of the finding lines is for the given 1-based source line (the runners' -match ":ln:").</summary>
    /// <param name="pLeaks">Finding lines.</param>
    /// <param name="pLine">Source line.</param>
    /// <returns>True when a finding sits at the line.</returns>
    class function AtLine(const pLeaks: TArray<string>; pLine: Integer): Boolean;
    /// <summary>1-based line of the first line of a file that matches a regular expression.</summary>
    /// <param name="pText">File text.</param>
    /// <param name="pRx">Regular expression.</param>
    /// <returns>The line; -1 when no line matches.</returns>
    class function LineRx(const pText, pRx: string): Integer;
    /// <summary>Writes App.dpr over the given uses lines, indexes it (--project) and runs the purity verdict query with a WHERE condition; records the check 'V the fixture index was built'.</summary>
    /// <param name="pFx">The scratch folder; the fixture units are already written in it.</param>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pUses">Uses lines of App.dpr, without the closing semicolon.</param>
    /// <param name="pWhere">Condition after WHERE (columns of symbols s and symbol_facts f).</param>
    /// <returns>Rows name, effect_free, effect_summary, effect_witness.</returns>
    class function PurityRows(pFx: TC4Fx; pRec: TC4Rec; const pUses, pWhere: string): TTwinRows;
    /// <summary>The purity facts of one routine name from a query result.</summary>
    /// <param name="pRows">Rows with columns name, effect_free, effect_summary, effect_witness.</param>
    /// <param name="pName">Routine name.</param>
    /// <returns>The facts; Found is false when the routine has no row.</returns>
    class function FactOf(const pRows: TTwinRows; const pName: string): TT4Fact;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

class function TT4.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4bs2\fixtures\' + pName + '.txt'), TEncoding.ASCII);
end;

class procedure TT4.PutFix(pFx: TC4Fx; const pFixName, pTarget, pUnit: string);
begin
  var Txt: string:= Fix(pFixName);
  if pUnit <> '' then
    Txt:= StringReplace(Txt, 'UNITNAME', pUnit, [rfReplaceAll]);
  pFx.Put(pTarget, Txt);
end;

class procedure TT4.PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
begin
  PutFix(pFx, pFixName, pTarget, '');
end;

class function TT4.LinesMatching(const pOut, pRx: string): TArray<string>;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= pOut;
    var R: TArray<string>:= nil;
    for var S: string in L do
      if TRegEx.IsMatch(S, pRx, [roIgnoreCase]) then
        R:= R + [S];
    Result:= R;
  finally
    L.Free;
  end;
end;

class function TT4.AtLine(const pLeaks: TArray<string>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var S: string in pLeaks do
    if TRegEx.IsMatch(S, ':' + IntToStr(pLine) + ':') then
      Exit(True);
end;

class function TT4.LineRx(const pText, pRx: string): Integer;
begin
  Result:= -1;
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= pText;
    for var I: Integer:= 0 to L.Count - 1 do
      if TRegEx.IsMatch(L[I], pRx) then
        Exit(I + 1);
  finally
    L.Free;
  end;
end;

class function TT4.PurityRows(pFx: TC4Fx; pRec: TC4Rec; const pUses, pWhere: string): TTwinRows;
begin
  pFx.Put('App.dpr', 'program App;'#10'uses'#10 + pUses + ';'#10'begin'#10'end.'#10);
  var Db: string:= pFx.P('App.sqlite');
  TT3.Go(pFx, ['index', '--project', pFx.P('App.dpr'), '--db', Db]);
  pRec.Add('V the fixture index was built', TFile.Exists(Db), Db);
  Result:= TT3.Sql(pFx, Db, 'SELECT s.name, f.effect_free, f.effect_summary, f.effect_witness FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE ' + pWhere);  // dl:ok sql-injection-concat@95b2 -- REVIEWED 2026-12-06 DTEST4B: pWhere is a literal condition passed by the twins, never external input
end;

class function TT4.FactOf(const pRows: TTwinRows; const pName: string): TT4Fact;
begin
  Result.Found:= False;
  Result.Free:= '';
  Result.Sum:= '';
  Result.Why:= '';
  for var I: Integer:= 0 to pRows.Count - 1 do
    if pRows.Cell(I, 'name') = pName then
    begin
      Result.Found:= True;
      Result.Free:= pRows.Cell(I, 'effect_free');
      Result.Sum:= pRows.Cell(I, 'effect_summary');
      Result.Why:= pRows.Cell(I, 'effect_witness');
      Exit;
    end;
end;

end.
