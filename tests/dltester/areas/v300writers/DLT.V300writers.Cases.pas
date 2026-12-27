unit DLT.V300writers.Cases;

/// <summary>2.10 R5: writing commands DLT.V290encproof.Cases has no case for: the writers of the field repository.</summary>
/// <remarks>All of them work from one text export of a repository, tests\fixtures\v300\writers\orders.txt; its event code holds the word
/// of the proof, so text outside ASCII also comes out of the repository into a unit.</remarks>

interface

uses
  DLT.V290encproof.Core;

/// <summary>The cases, each named as its writer is in the catalogue.</summary>
/// <param name="pRepo">Root of the repository.</param>
/// <returns>The cases.</returns>
function WriterCases(const pRepo: string): TArray<TEncCase>;

/// <summary>Fixes without a folder in tests\autofix\fixtures: one unit of another test for each, listed in
/// tests\fixtures\v300\writers\fixes.tsv.</summary>
/// <param name="pRepo">Root of the repository.</param>
/// <returns>The cases, named `fix:<rule>`.</returns>
function MoreFixCases(const pRepo: string): TArray<TEncCase>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.V290encproof.Cases;

const
  EXPORT_NAME = 'orders.txt';
  { the same repository with one column under another name }
  EXPORT_NEXT = 'orders2.txt';
  FILL = 'repo|restore|--repo|{D}\r.dlrepo|--in|{D}\' + EXPORT_NAME;
  FILL_NEXT = 'repo|restore|--repo|{D}\r2.dlrepo|--in|{D}\' + EXPORT_NEXT;
  REPO = '|--repo|{D}\r.dlrepo|--apply';
  REPO_NEXT = '|--repo|{D}\r2.dlrepo|--apply|--no-backup|--no-manifest';
  GEN_ORM = 'repo|gen-orm|--code-dir|{D}|--no-manifest|--no-backup' + REPO;

type
  TFiles = TArray<TPair<string, string>>;

function Loaded(const pPath: string): string;
begin
  Result:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(pPath)).Replace(#13#10, #10).Replace(#10, #13#10);
end;

function WriterCases(const pRepo: string): TArray<TEncCase>;
var
  Cases: TArray<TEncCase>;
  Stored: TFiles;

  { the forms and units of a fixture folder beside the repository; a program there is only for its own test }
  function Form(const pFolder: string): TFiles;
  begin
    Result:= Stored;
    for var F: string in TDirectory.GetFiles(TPath.Combine(pRepo, 'tests\fixtures\fieldrepo\' + pFolder)) do
      if MatchText(ExtractFileExt(F), ['.pas', '.dfm']) then Result:= Result + [TPair<string, string>.Create(ExtractFileName(F), Loaded(F))];
  end;

  procedure Add(const pName: string; const pFiles: TFiles; const pSteps: TArray<string>);
  begin
    var C: TEncCase:= Default(TEncCase);
    C.Name := pName;
    C.Files:= pFiles;
    C.Steps:= pSteps;
    Cases:= Cases + [C];
  end;

begin
  Cases:= nil;
  var Text: string:= Loaded(TPath.Combine(pRepo, 'tests\fixtures\v300\writers\' + EXPORT_NAME));
  Stored:= [TPair<string, string>.Create(EXPORT_NAME, Text), TPair<string, string>.Create(EXPORT_NEXT, Text.Replace('ORDERS|REFNO]', 'ORDERS|REFNR]'))];
  Add('repo gen-handlers', Form('handlers'), [FILL, 'repo|gen-handlers|--dfm|{D}\uGen.dfm' + REPO]);
  Add('repo gen-calc', Form('handlers'), [FILL, 'repo|gen-calc|--dfm|{D}\uGen.dfm' + REPO]);
  Add('repo gen-maxlen', Form('handlers'), [FILL, 'repo|gen-maxlen|--code-dir|{D}' + REPO]);
  Add('repo renumber-regions', Form('handlers'), [FILL, 'repo|renumber-regions|--code-dir|{D}' + REPO]);
  Add('repo write-dfm', Form('handlers'), [FILL, 'repo|write-dfm|--dfm|{D}\uGen.dfm|--direction|repo-to-dfm|--dataset|memOrders|--names|all' + REPO]);
  Add('repo gen-events', Form('eventgen'), [FILL, 'repo|gen-events|--dfm|{D}\uEventGen.dfm|--to|tvOrders' + REPO]);
  Add('repo write-grid', Form('eventgen'), [FILL, 'repo|write-grid|--dfm|{D}\uEventGen.dfm|--to|tvOrders' + REPO]);
  Add('repo copy-grid', Form('gridcopy'), [FILL, 'repo|copy-grid|--dfm|{D}\uCopy.dfm|--from|tvMain|--to|bvMain' + REPO]);
  Add('repo update-orm', Stored, [FILL, FILL_NEXT, GEN_ORM, '!seed|?ORDERS.PAS', 'repo|update-orm|--code-dir|{D}' + REPO_NEXT]);
  Add('repo adopt-regions', Stored, [FILL, FILL_NEXT, GEN_ORM, '!seed|?ORDERS.PAS', 'repo|adopt-regions|--code-dir|{D}' + REPO.Replace('r.dlrepo', 'r.dlrepo|--no-backup|--no-manifest')]);
  Result:= Cases;
end;

{ the files of a list row: a unit, or the units of a folder (mask) }
function FilesOfRow(const pPath: string): TArray<string>;
begin
  if not pPath.Contains('*') then Exit(TArray<string>.Create(pPath));
  Result:= nil;
  for var F: string in TDirectory.GetFiles(ExtractFilePath(pPath), ExtractFileName(pPath)) do
    if not F.EndsWith('.fixed.pas') then Result:= Result + [F];
end;

{ 1-based number of the line with pPart }
function LineOf(const pText, pPart: string): string;
begin
  var Place: Integer:= pText.IndexOf(pPart);
  Assert(Place >= 0, pPart);
  Result:= IntToStr(Length(pText.Substring(0, Place).Split([#13#10])));
end;

{ the case pFrom of v290encproof under the name of a fix, with pStep in place of its last pDrop steps }
function Derived(const pAll: TArray<TEncCase>; const pFrom, pRule: string; pDrop: Integer; const pSteps: TArray<string>): TEncCase;
begin
  for var C: TEncCase in pAll do
    if C.Name = pFrom then
    begin
      Result:= C;
      Result.Name := 'fix:' + pRule;
      Result.Steps:= Copy(C.Steps, 0, Length(C.Steps) - pDrop) + pSteps;
      Exit;
    end;
  raise EArgumentException.Create('no case ' + pFrom);
end;

{ the fixes that need a unit of their own: a line, a project, a rule set or an older step }
function HandFixCases(const pRepo: string): TArray<TEncCase>;
const
  LINES = #13#10;
  LIMIT_PAS = 'unit LimitU; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'function Total: Integer; // ' + ENC_WORD + LINES + LINES + 'implementation' + LINES + LINES +
    'function Total: Integer;' + LINES + 'begin' + LINES + '  { ' + ENC_WORD + ' } Result:= 4711; // ' + ENC_WORD + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  NEST_PAS = 'unit WithU; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'procedure Go;' + LINES + LINES + 'implementation' + LINES + LINES + 'type' + LINES +
    '  TInner = record' + LINES + '    X: Integer;' + LINES + '  end;' + LINES + '  TOuter = record' + LINES + '    S: string;' + LINES + '    I: TInner;' + LINES + '  end;' + LINES + LINES +
    'procedure Go;' + LINES + 'var' + LINES + '  P: TOuter;' + LINES + 'begin' + LINES + '  with P do' + LINES + '  begin' + LINES + '    S:= ''' + ENC_WORD + '''; // ' + ENC_WORD + LINES +
    '    with I do' + LINES + '      X:= 1; // ' + ENC_WORD + LINES + '  end;' + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  CAST_PAS = 'unit WithU; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'type' + LINES + '  TThing = class' + LINES + '    procedure Go(const pText: string);' + LINES + '  end;' + LINES + LINES +
    'procedure Go;' + LINES + LINES + 'implementation' + LINES + LINES + 'procedure TThing.Go(const pText: string);' + LINES + 'begin' + LINES + 'end;' + LINES + LINES +
    'procedure Go;' + LINES + 'var' + LINES + '  Thing: TThing;' + LINES + 'begin' + LINES + '  Thing:= nil;' + LINES + '  { ' + ENC_WORD + ' } TThing(Thing).Go(''' + ENC_WORD + '''); // ' + ENC_WORD + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  { a variable outside with the name of a field: the with hides it }
  HIDE_PAS = 'unit WithU; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'procedure Go;' + LINES + LINES + 'implementation' + LINES + LINES + 'type' + LINES +
    '  TPart = record' + LINES + '    S: string;' + LINES + '  end;' + LINES + LINES + 'var' + LINES + '  S: string; // ' + ENC_WORD + LINES + LINES + 'procedure Go;' + LINES + 'var' + LINES + '  P: TPart;' + LINES +
    'begin' + LINES + '  S:= ''' + ENC_WORD + ''';' + LINES + '  with P do' + LINES + '    S:= ''' + ENC_WORD + '''; // ' + ENC_WORD + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  SITE_PAS = 'unit uCsLog; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'type' + LINES + '  TCsLogger = class' + LINES + '  public' + LINES + '    procedure Send(const S: string);' + LINES + '  end;' + LINES + LINES +
    'var' + LINES + '  CsSite: TCsLogger;' + LINES + LINES + 'implementation' + LINES + LINES + 'procedure TCsLogger.Send(const S: string);' + LINES + 'begin' + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  NEEDS_PAS = 'unit uImplUse; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'procedure DoIt; // ' + ENC_WORD + LINES + LINES + 'implementation' + LINES + LINES + 'procedure DoIt;' + LINES + 'begin' + LINES +
    '  CsSite.Send(''' + ENC_WORD + '''); // ' + ENC_WORD + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  STUB_PAS = 'unit System;' + LINES + 'interface' + LINES + 'implementation' + LINES + 'end.' + LINES;
  FIX = 'lint|--in|{D}\%0:s|--fix|--fix-rule|%1:s|--enable|%1:s|--apply|--no-backup';
  DB = '|--db|{D}\p.sqlite';
  PROJECT = '|--project|{D}\Demo.dproj|--library-db|none' + DB;
  INDEX = 'index|{D}' + DB + '|--library-db|none';
  UNGATED = '|--no-compile-gate';
  LINE = '|--fix-line|';
begin
  var All: TArray<TEncCase>:= EncVerbCases(pRepo);

  { a unit in the place of WithU in the project of 'unwith, literals' }
  var InProject: TFunc<string, string, string, TEncCase>:=
    function(pRule, pText, pMark: string): TEncCase
    begin
      Result:= Derived(All, 'unwith, literals', pRule, 1, []);
      Result.Files:= Copy(Result.Files);
      Result.Files[0].Value:= pText;
      Result.Steps:= [INDEX, Format(FIX, ['WithU.pas', pRule]) + PROJECT + LINE + LineOf(pText, pMark)];
    end;

  var Limit: TEncCase:= Default(TEncCase);
  Limit.Name := 'fix:extract-constant';
  Limit.Files:= [TPair<string, string>.Create('LimitU.pas', LIMIT_PAS)];
  Limit.Steps:= [Format(FIX, ['LimitU.pas', 'extract-constant']) + UNGATED + '|--name|ORDER_LIMIT' + LINE + LineOf(LIMIT_PAS, '4711')];
  var Order: TEncCase:= Default(TEncCase);
  Order.Name := 'fix:uses-not-alphabetical';
  Order.Files:= [TPair<string, string>.Create('before.pas', Loaded(TPath.Combine(pRepo, 'tests\fixtures\v167\autofix\uses-not-alphabetical\before.pas'))),
                 TPair<string, string>.Create('drag-lint-lint.json', Loaded(TPath.Combine(pRepo, 'tests\fixtures\v167\autofix\strict\drag-lint-lint.json')))];
  Order.Steps:= [Format(FIX, ['before.pas', 'uses-not-alphabetical']) + UNGATED + '|--config|{D}\drag-lint-lint.json'];
  var Needs: TEncCase:= Default(TEncCase);
  Needs.Name := 'fix:unit-missing-from-uses';
  Needs.Files:= [TPair<string, string>.Create('uImplUse.pas', NEEDS_PAS), TPair<string, string>.Create('uCsLog.pas', SITE_PAS), TPair<string, string>.Create('System.pas', STUB_PAS)];
  Needs.Steps:= [INDEX, Format(FIX, ['uImplUse.pas', 'unit-missing-from-uses']) + '|--rule|unit-missing-from-uses' + UNGATED + DB];
  var Raised: TEncCase:= Derived(All, 'exceptions-sync', 'raise-bare-exception', 0, [INDEX]);
  Raised.Steps:= Raised.Steps + [Format(FIX, ['Raiser.pas', 'raise-bare-exception']) + UNGATED + '|--library-db|none|--config|{D}\drag-lint-lint.json' + DB + LINE + LineOf(Raised.Files[0].Value, 'raise Exception')];
  var Plain: TEncCase:= Derived(All, 'unwith, literals', 'with-statement', 1, []);
  Result:= [Limit, Order, Needs, Raised, InProject('with-statement', Plain.Files[0].Value, 'with P do'), InProject('nested-with', NEST_PAS, 'with I do'),
    InProject('with-hides-outer-symbol', HIDE_PAS, 'with P do'), InProject('redundant-cast', CAST_PAS, 'TThing(Thing)')];
end;
function MoreFixCases(const pRepo: string): TArray<TEncCase>;
const
  LIST = 'tests\fixtures\v300\writers\fixes.tsv';
  WRITE = '|--fix|--fix-rule|%0:s|--enable|%0:s|--apply|--no-backup|--no-compile-gate';
  LIBRARY_SOURCE = 'tests\lint-claims\b\library'; { a stand-in with TObject }
  LIBRARY_DB = '{D}\lib.sqlite';
begin
  Result:= HandFixCases(pRepo);
  for var Line: string in TFile.ReadAllLines(TPath.Combine(pRepo, LIST)) do
  begin
    { rule, unit or mask, file = lint of the unit / index = lint-all with an index / library = with a library index too }
    var Cells: TArray<string>:= Line.Split([#9]);
    if Line.StartsWith('#') or (Length(Cells) < 3) then Continue; // dl:ok magic-literal@1478 -- three columns, named above
    var C: TEncCase:= Default(TEncCase);
    C.Name:= 'fix:' + Cells[0];
    for var Path: string in FilesOfRow(TPath.Combine(pRepo, Cells[1].Replace('/', '\'))) do
    begin
      C.Files:= C.Files + [TPair<string, string>.Create(ExtractFileName(Path), Loaded(Path))];
      var Form: string:= ChangeFileExt(Path, '.dfm');
      if not SameText(ExtractFileExt(Path), '.dfm') and TFile.Exists(Form) then C.Files:= C.Files + [TPair<string, string>.Create(ExtractFileName(Form), Loaded(Form))];
    end;
    var Lib: string:= (if Cells[2] = 'library' then LIBRARY_DB else 'none');
    var Db: string:= '|--db|{D}\p.sqlite|--library-db|' + Lib;
    if Cells[2] = 'file' then C.Steps:= ['lint|--file|{D}\' + C.Files[0].Key + Format(WRITE, [Cells[0]])]
    else C.Steps:= ['index|{D}' + Db, 'lint-all' + Db + Format(WRITE, [Cells[0]])];
    if Cells[2] = 'library' then C.Steps:= ['index|' + TPath.Combine(pRepo, LIBRARY_SOURCE) + '|--db|' + LIBRARY_DB + '|--library-db|none'] + C.Steps;
    Result:= Result + [C];
  end;
end;

end.
