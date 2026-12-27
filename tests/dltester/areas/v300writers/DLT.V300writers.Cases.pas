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
  System.Generics.Collections;

const
  EXPORT_NAME = 'orders.txt';
  { the same repository with one column under another name }
  EXPORT_NEXT = 'orders2.txt';
  FILL = 'repo|restore|--repo|{D}\r.dlrepo|--in|{D}\' + EXPORT_NAME;
  FILL_NEXT = 'repo|restore|--repo|{D}\r2.dlrepo|--in|{D}\' + EXPORT_NEXT;
  REPO = '|--repo|{D}\r.dlrepo|--apply';
  REPO_NEXT = '|--repo|{D}\r2.dlrepo|--apply|--no-backup|--no-manifest';
  GEN_ORM = 'repo|gen-orm|--code-dir|{D}|--no-manifest|--no-backup' + REPO;
  GEN_SERVICE = 'repo|gen-dataservice|--server-dir|{D}|--client-dir|{D}';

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
  Add('repo gen-dataservice', Stored, [FILL, FILL_NEXT, GEN_SERVICE + '|--no-backup|--no-manifest' + REPO, '!seed|uORDERS_*.PAS', GEN_SERVICE + REPO_NEXT]);
  Result:= Cases;
end;

function MoreFixCases(const pRepo: string): TArray<TEncCase>;
const
  LIST = 'tests\fixtures\v300\writers\fixes.tsv';
  WRITE = '|--fix|--fix-rule|%0:s|--enable|%0:s|--apply|--no-backup|--no-compile-gate';
  DB = '{D}\p.sqlite|--library-db|none';
begin
  Result:= nil;
  for var Line: string in TFile.ReadAllLines(TPath.Combine(pRepo, LIST)) do
  begin
    { rule, unit, file = lint of the unit / index = lint-all with an index }
    var Cells: TArray<string>:= Line.Split([#9]);
    if Line.StartsWith('#') or (Length(Cells) < 3) then Continue; // dl:ok magic-literal -- three columns, named above
    var Path: string:= TPath.Combine(pRepo, Cells[1].Replace('/', '\'));
    var C: TEncCase:= Default(TEncCase);
    C.Name := 'fix:' + Cells[0];
    C.Files:= [TPair<string, string>.Create(ExtractFileName(Path), Loaded(Path))];
    var Form: string:= ChangeFileExt(Path, '.dfm');
    if (ExtractFileExt(Path) <> '.dfm') and TFile.Exists(Form) then C.Files:= C.Files + [TPair<string, string>.Create(ExtractFileName(Form), Loaded(Form))];
    if Cells[2] = 'index' then C.Steps:= ['index|{D}|--db|' + DB, 'lint-all|--db|' + DB + Format(WRITE, [Cells[0]])]
    else C.Steps:= ['lint|--file|{D}\' + ExtractFileName(Path) + Format(WRITE, [Cells[0]])];
    Result:= Result + [C];
  end;
end;

end.
