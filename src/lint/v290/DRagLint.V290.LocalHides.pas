unit DRagLint.V290.LocalHides;

{ local-hides-unit-level-name: inside the routine the name means the local one, and the variable, constant or function of the unit cannot
  be reached without its unit name. Asked is what the routine can SEE: names its own unit declares above it, and the interface sections of
  the units it uses. A name that exists somewhere else in the project is no finding. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a local name hides a unit-level one.</summary>
  RULE_HIDES_UNIT_NAME = 'local-hides-unit-level-name';

/// <summary>Finds local variables and parameters with the name of a unit-level variable, constant or function without parameters.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per routine and name, on the local declaration. Silent without an index, for a type or a routine with parameters
/// (a use of those cannot be mistaken for the local one), and for a parameter of a routine without a body here.</returns>
function CheckHidesUnitName(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , FireDAC.Comp.Client
  , DRagLint.V270.Support
  ;

const
  { The unary plus keeps SQLite on the index of the names: a unit has few locals, a project many symbols. }
  SQL_HIDDEN = 'SELECT l.name, l.kind AS lkind, l.start_line, l.start_col, r.name AS routine, r.impl_start_line, u.kind AS ukind, u.start_line AS uline, ' +
    'f.path AS upath, u.file_id AS ufile ' +
    'FROM symbols l JOIN symbols r ON r.id = l.parent_id AND r.impl_start_line > 0 ' +
    'JOIN symbols u ON u.name = l.name COLLATE NOCASE AND u.kind IN (''var'', ''const'', ''function'') AND COALESCE(u.signature, '''') NOT LIKE ''%(%'' ' +
    'JOIN symbols p ON p.id = u.parent_id AND p.kind IN (''unit'', ''program'') JOIN files f ON f.id = u.file_id ' +
    'WHERE l.file_id = :p0 AND l.kind IN (''local_var'', ''param'') ' +
    'AND ((+u.file_id = l.file_id AND u.start_line < r.impl_start_line) ' +
    'OR (u.section = ''interface'' AND EXISTS (SELECT 1 FROM unit_uses w WHERE w.file_id = l.file_id AND w.target_file_id = u.file_id))) ' +
    'ORDER BY l.start_line, l.start_col, (u.file_id <> l.file_id)';
  MSG_HIDES = '%s %s of %s hides the %s of that name in %s line %d: a use inside the routine means the local one. Give it a name of its own';

function CheckHidesUnitName(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if (AUnit.Ctx.Store = nil) or (AUnit.Ctx.FileId = 0) then Exit;
  var LReader: TIndexReader:= TIndexReader.Create(AUnit.Ctx.Store);
  var LRows: TFDQuery:= nil;
  try
    if not LReader.Ready then Exit;
    LRows:= LReader.Open(SQL_HIDDEN, [AUnit.Ctx.FileId]);
    var LLast: string:= '';
    while not LRows.Eof do
    begin
      var LKey: string:= Format('%d|%d', [LRows.FieldByName('start_line').AsInteger, LRows.FieldByName('start_col').AsInteger]);  // dl:ok field-by-name-in-loop@8d33 -- REVIEWED 2026-12-25 W37: a unit has few hidden names
      if LKey <> LLast then
      begin
        LLast:= LKey;
        var LFinding: TLintFinding:= Default(TLintFinding);
        LFinding.RuleId:= RULE_HIDES_UNIT_NAME;
        LFinding.FileId:= AUnit.Ctx.FileId;
        LFinding.FilePath:= AUnit.Ctx.Path;
        LFinding.StartLine:= LRows.FieldByName('start_line').AsInteger;
        LFinding.EndLine:= LFinding.StartLine;
        LFinding.StartCol:= LRows.FieldByName('start_col').AsInteger;
        LFinding.EndCol:= LFinding.StartCol + Length(LRows.FieldByName('name').AsString);
        LFinding.SymbolName:= LRows.FieldByName('name').AsString;
        LFinding.Message:= Format(MSG_HIDES, [if LRows.FieldByName('lkind').AsString = 'param' then 'Parameter' else 'Local variable', LFinding.SymbolName,
          LRows.FieldByName('routine').AsString, LRows.FieldByName('ukind').AsString.Replace('var', 'variable').Replace('const', 'constant'),
          if LRows.FieldByName('ufile').AsLargeInt = AUnit.Ctx.FileId then 'this unit,' else ExtractFileName(LRows.FieldByName('upath').AsString),
          LRows.FieldByName('uline').AsInteger]);
        Result:= Result + [LFinding];
      end;
      LRows.Next;
    end;
  finally
    LRows.Free;
    LReader.Free;
  end;
end;

end.
