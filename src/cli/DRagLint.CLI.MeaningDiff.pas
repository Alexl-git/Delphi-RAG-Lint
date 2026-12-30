unit DRagLint.CLI.MeaningDiff;

/// <summary>`drag-lint diff --db <old> --db <new> --meaning`: existing uses of a name that mean something else after a change.</summary>

interface

uses
  DRagLint.CLI.Common;

/// <summary>Prints the answer of CompareMeanings as text or JSON.</summary>
/// <param name="pArgs">Two --db paths, old first; --json.</param>
/// <returns>0 no finding; 1 findings; 2 an index cannot be read.</returns>
/// <remarks>The caller has checked that both files exist. Read-only.</remarks>
function DoMeaningDiff(const pArgs: TArgs): Integer;

implementation

uses
  System.SysUtils,
  System.JSON,
  DRagLint.Core.JsonFile,
  DRagLint.Query.MeaningDiff;

const
  EXIT_FINDINGS = 1;
  EXIT_FAILED = 2;
  CAUSE_HEADS: array[TMeaningCause] of string = ('A new name hides an old one', 'A new overload takes the call',
    'A unit added to the uses list hides an old name', 'The order of the uses list gives a name another unit');

function Place(const pFile: string; pLine: Integer): string;
begin
  Result:= if pFile = '' then 'library' else Format('%s:%d', [pFile, pLine]);
end;

{ The parameters of a routine. The index holds other things for a field, a type or a value: they are left out. }
function Shown(const pTarget, pSignature: string): string;
begin
  Result:= if pSignature.StartsWith('(') or pSignature.StartsWith(':') then pTarget + pSignature else pTarget;
end;

procedure WriteText(const pDiff: TMeaningDiff);
begin
  for var Cause: TMeaningCause:= Low(TMeaningCause) to High(TMeaningCause) do
  begin
    var Headed: Boolean:= False;
    for var Item: TMeaningFinding in pDiff.Findings do
    begin
      if Item.Cause <> Cause then Continue;
      if not Headed then Writeln(CAUSE_HEADS[Cause], ':');
      Headed:= True;
      Writeln('  ', Item.Name);
      Writeln('    before: ', Shown(Item.OldTarget, Item.OldSignature));
      Writeln('    now:    ', Shown(Item.NewTarget, Item.NewSignature), '  (', Place(Item.NewFile, Item.NewLine), ')');
      for var Site: TMeaningSite in Item.Sites do
        Writeln('    use:    ', Site.FilePath, ':', Site.Line, ':', Site.Col, if Site.Routine = '' then '' else '  in ' + Site.Routine);
    end;
    if Headed then Writeln;
  end;
  for var FilePath: string in pDiff.OrderOnly do
    Writeln('note: ', FilePath, ': the uses list has another order; no name comes from another unit because of it.');
  Writeln(Format('Summary: %d findings; %d uses compared, %d changed for a plain reason (moved, removed, another class, override), %d not known.',
    [Length(pDiff.Findings), pDiff.Compared, pDiff.PlainChanges, pDiff.NotKnown]));
end;

procedure WriteJson(const pDiff: TMeaningDiff);
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    var Findings: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('findings', Findings);
    for var Item: TMeaningFinding in pDiff.Findings do
    begin
      var Row: TJSONObject:= TJSONObject.Create;
      Findings.AddElement(Row);
      Row.AddPair('cause', MEANING_CAUSE_IDS[Item.Cause]).AddPair('name', Item.Name);
      Row.AddPair('before', Item.OldTarget).AddPair('before_signature', Item.OldSignature);
      Row.AddPair('now', Item.NewTarget).AddPair('now_signature', Item.NewSignature);
      Row.AddPair('now_file', Item.NewFile).AddPair('now_line', TJSONNumber.Create(Item.NewLine));
      var Sites: TJSONArray:= TJSONArray.Create;
      Row.AddPair('uses', Sites);
      for var Site: TMeaningSite in Item.Sites do
        Sites.AddElement(TJSONObject.Create.AddPair('file', Site.FilePath).AddPair('line', TJSONNumber.Create(Site.Line))
          .AddPair('col', TJSONNumber.Create(Site.Col)).AddPair('routine', Site.Routine));
    end;
    var Order: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('uses_order_only', Order);
    for var FilePath: string in pDiff.OrderOnly do Order.Add(FilePath);
    var Warnings: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('warnings', Warnings);
    for var Warning: string in pDiff.Warnings do Warnings.Add(Warning);
    Doc.AddPair('compared', TJSONNumber.Create(pDiff.Compared));
    Doc.AddPair('plain_changes', TJSONNumber.Create(pDiff.PlainChanges));
    Doc.AddPair('not_known', TJSONNumber.Create(pDiff.NotKnown));
    Writeln(JsonDocText(Doc));
  finally
    Doc.Free;
  end;
end;

function DoMeaningDiff(const pArgs: TArgs): Integer;
begin
  var Diff: TMeaningDiff;
  try
    Diff:= CompareMeanings(pArgs.DbPaths[0], pArgs.DbPaths[1]);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: diff --meaning: ', E.Message);
      Exit(EXIT_FAILED);
    end;
  end;
  for var Warning: string in Diff.Warnings do Writeln(ErrOutput, 'drag-lint: note: ', Warning);
  if pArgs.AsJson then WriteJson(Diff) else WriteText(Diff);
  Result:= if Length(Diff.Findings) > 0 then EXIT_FINDINGS else 0;
end;

end.
