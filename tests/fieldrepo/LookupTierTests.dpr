program LookupTierTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.62 lane LOOKUP-SPEC (commit 1) -- console tests for DRagLint.FieldRepo.LookupTier: the
  fieldrepo.lookup.* project settings (spec docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md
  section 6.4, contract docs\superpowers\specs\2026-12-01-contracts-162.md sections 2.2 and 6): the defaults, one
  value of each key, the two keys removed in 1.62 (warning, no error), bad values (default + one warning), and the
  file path through TProjectSettings.

  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas',
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DRagLint.Project.Settings,
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.FieldRepo.LookupTier in '..\..\src\sql\DRagLint.FieldRepo.LookupTier.pas',
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Project.OwnRoots in '..\..\src\project\DRagLint.Project.OwnRoots.pas';

var
  GPass: Integer = 0;
  GFail: Integer = 0;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function Joined(const pList: TArray<string>): string;
begin
  Result:= string.Join(',', pList);
end;

function HasWarning(const pSettings: TLookupSettings; const pPart: string): Boolean;
var
  W: string;
begin
  Result:= False;
  for W in pSettings.Warnings do
    if W.Contains(pPart) then Exit(True);
end;

procedure CheckDefaults(const pTag: string; const pS: TLookupSettings);
begin
  Check(pTag + ': tier not set (0)', pS.Tier = 0, IntToStr(pS.Tier));
  Check(pTag + ': local.component = table', pS.LocalComponent = 'table', pS.LocalComponent);
  Check(pTag + ': local.module not set', pS.LocalModule = '', pS.LocalModule);
  Check(pTag + ': layer.impl = none', pS.LayerImpl = 'none', pS.LayerImpl);
  Check(pTag + ': layer.tables empty', Length(pS.LayerTables) = 0, Joined(pS.LayerTables));
  Check(pTag + ': layer.tables_exclude empty', Length(pS.LayerTablesExclude) = 0, Joined(pS.LayerTablesExclude));
  Check(pTag + ': safe / unsafe members empty', (Length(pS.SafeMembers) = 0) and (Length(pS.UnsafeMembers) = 0));
  Check(pTag + ': load_commands = [cmdTableLoad]', Joined(pS.LoadCommands) = 'cmdTableLoad', Joined(pS.LoadCommands));
  Check(pTag + ': loaders empty', Length(pS.Loaders) = 0);
end;

procedure TestDefaults;
var
  S: TLookupSettings;
begin
  S:= ReadLookupSettings(nil);
  CheckDefaults('D1 nil settings', S);
  Check('D1 nil settings: no warnings', Length(S.Warnings) = 0, Joined(S.Warnings));
  S:= ParseLookupSettings('');
  CheckDefaults('D2 empty text', S);
  S:= ParseLookupSettings('{"fieldrepo": {"bde": "full"}}');
  CheckDefaults('D3 no lookup object', S);
  Check('D3 no lookup object: no warnings', Length(S.Warnings) = 0, Joined(S.Warnings));
end;

procedure TestEveryKey;
const
  JSON =
    '{"fieldrepo": {"bde": "readonly", "lookup": {' +
    '  "tier": 2,' +
    '  "local": {"component": "Query", "module": " dmLookups "},' +
    '  "layer": {"impl": "orm3", "tables": ["COUNTRY", "CURRENCY"], "tables_exclude": ["BIGLOG"]},' +
    '  "safe_members": ["Locate"],' +
    '  "unsafe_members": ["Refresh"],' +
    '  "load_commands": ["cmdTableLoad", "cmdLookupLoad"],' +
    '  "loaders": [{"routine": "uData.LoadTable", "dataset": 0, "table": 1, "where": 2}, {"routine": "Fill", "dataset": 1}]' +
    '}}}';
var
  S: TLookupSettings;
begin
  S:= ParseLookupSettings(JSON);
  Check('K1 tier = 2', S.Tier = 2, IntToStr(S.Tier));
  Check('K2 local.component = query (case-insensitive)', S.LocalComponent = 'query', S.LocalComponent);
  Check('K3 local.module trimmed', S.LocalModule = 'dmLookups', S.LocalModule);
  Check('K4 layer.impl = orm3', S.LayerImpl = 'orm3', S.LayerImpl);
  Check('K5 layer.tables', Joined(S.LayerTables) = 'COUNTRY,CURRENCY', Joined(S.LayerTables));
  Check('K6 layer.tables_exclude', Joined(S.LayerTablesExclude) = 'BIGLOG', Joined(S.LayerTablesExclude));
  Check('K7 safe_members', Joined(S.SafeMembers) = 'Locate', Joined(S.SafeMembers));
  Check('K8 unsafe_members', Joined(S.UnsafeMembers) = 'Refresh', Joined(S.UnsafeMembers));
  Check('K9 load_commands', Joined(S.LoadCommands) = 'cmdTableLoad,cmdLookupLoad', Joined(S.LoadCommands));
  Check('K10 two loaders', Length(S.Loaders) = 2, IntToStr(Length(S.Loaders)));
  if Length(S.Loaders) = 2 then
  begin
    Check('K11 loader 0 routine + args', (S.Loaders[0].Routine = 'uData.LoadTable') and (S.Loaders[0].DatasetArg = 0)
      and (S.Loaders[0].TableArg = 1) and (S.Loaders[0].WhereArg = 2));
    Check('K12 loader 1 absent args = -1', (S.Loaders[1].Routine = 'Fill') and (S.Loaders[1].DatasetArg = 1)
      and (S.Loaders[1].TableArg = -1) and (S.Loaders[1].WhereArg = -1));
  end;
  Check('K13 a clean file has no warnings', Length(S.Warnings) = 0, Joined(S.Warnings));
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"tier": "3"}}}');
  Check('K14 tier as a string "3" = 3', S.Tier = 3, IntToStr(S.Tier));
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"layer": {"impl": "orm"}}}}');
  Check('K15 layer.impl orm = orm3 (alias)', S.LayerImpl = 'orm3', S.LayerImpl);
  Check('K16 layer.impl orm: no warning', Length(S.Warnings) = 0, Joined(S.Warnings));
end;

procedure TestRemovedKeys;
var
  S: TLookupSettings;
begin
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"tier": 3, "layer": {"impl": "orm3", "max_rows": 5000, ' +
    '"poll_seconds": 30}}}}');
  Check('R1 removed keys are not an error: tier still 3', S.Tier = 3, IntToStr(S.Tier));
  Check('R2 removed keys are not an error: impl still orm3', S.LayerImpl = 'orm3', S.LayerImpl);
  Check('R3 max_rows -> one warning', HasWarning(S, 'fieldrepo.lookup.layer.max_rows is no longer used (1.62)'),
    Joined(S.Warnings));
  Check('R4 poll_seconds -> one warning', HasWarning(S, 'fieldrepo.lookup.layer.poll_seconds is no longer used (1.62)'),
    Joined(S.Warnings));
  Check('R5 exactly two warnings', Length(S.Warnings) = 2, Joined(S.Warnings));
end;

procedure TestBadValues;
var
  S: TLookupSettings;
begin
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"tier": 4}}}');
  Check('B1 tier 4 -> not set', S.Tier = 0, IntToStr(S.Tier));
  Check('B1 tier 4 -> one warning naming the key', (Length(S.Warnings) = 1) and HasWarning(S, 'fieldrepo.lookup.tier'),
    Joined(S.Warnings));
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"local": {"component": "view"}}}}');
  Check('B2 component view -> table', S.LocalComponent = 'table', S.LocalComponent);
  Check('B2 component view -> one warning', (Length(S.Warnings) = 1) and HasWarning(S, 'local.component'),
    Joined(S.Warnings));
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"layer": {"impl": "rest"}}}}');
  Check('B3 impl rest -> none', S.LayerImpl = 'none', S.LayerImpl);
  Check('B3 impl rest -> one warning', (Length(S.Warnings) = 1) and HasWarning(S, 'layer.impl'), Joined(S.Warnings));
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"load_commands": "cmdTableLoad"}}}');
  Check('B4 load_commands not a list -> default', Joined(S.LoadCommands) = 'cmdTableLoad', Joined(S.LoadCommands));
  Check('B4 load_commands not a list -> one warning', (Length(S.Warnings) = 1) and HasWarning(S, 'load_commands'),
    Joined(S.Warnings));
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"loaders": [{"dataset": 0}]}}}');
  Check('B5 loader without routine -> dropped + warning', (Length(S.Loaders) = 0) and HasWarning(S, 'loaders[0]'),
    Joined(S.Warnings));
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": 3}}');
  CheckDefaults('B6 lookup not an object', S);
  Check('B6 lookup not an object -> one warning', Length(S.Warnings) = 1, Joined(S.Warnings));
  S:= ParseLookupSettings('{"fieldrepo": ');
  CheckDefaults('B7 file does not parse', S);
  Check('B7 file does not parse -> one warning, no exception', Length(S.Warnings) = 1, Joined(S.Warnings));
end;

procedure TestThroughSettingsFile;
var
  Anchor: string;
  Store: TProjectSettings;
  S: TLookupSettings;
begin
  Anchor:= TPath.Combine(TPath.GetTempPath, 'dl-lookuptier-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(TPath.Combine(Anchor, '_D-RAG'));
  try
    TFile.WriteAllText(TPath.Combine(Anchor, '_D-RAG\drag-lint-project.json'),
      '{"fieldrepo": {"lookup": {"tier": 1, "local": {"module": "dmMain"}}}}');
    Store:= TProjectSettings.Create(Anchor);
    try
      S:= ReadLookupSettings(Store);
    finally
      Store.Free;
    end;
    Check('F1 settings file: tier 1', S.Tier = 1, IntToStr(S.Tier));
    Check('F2 settings file: local.module', S.LocalModule = 'dmMain', S.LocalModule);
    Check('F3 settings file: other keys default', (S.LocalComponent = 'table') and (S.LayerImpl = 'none'));
  finally
    TDirectory.Delete(Anchor, True);
  end;
end;

begin
  try
    TestDefaults;
    TestEveryKey;
    TestRemovedKeys;
    TestBadValues;
    TestThroughSettingsFile;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unexpected exception ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln('SUMMARY pass=', GPass, ' fail=', GFail);
  if GFail > 0 then ExitCode:= 1;
end.
